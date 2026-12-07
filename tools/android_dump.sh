#!/usr/bin/env bash
# android_dump.sh - Informe de datos de un dispositivo Android por ADB (móvil, tablet, TV, reloj, coche...).
# SOLO LEE: no modifica nada en el dispositivo. El informe (ai_report.md) está pensado para dárselo a una IA, que
# generará después un .sh de debloat específico para ese dispositivo.
#
#   ./android_dump.sh [collect] [-s SERIAL] [--connect IP:PUERTO] [--raw none|lite|full] [--labels] [--logs]
#                               [--no-redact] [-o CARPETA]
#
# Resultado: android_dump_<modelo>_<fecha>/  +  .tar.gz (y .zip si hay `zip`). ai_report.md es suficiente para la IA.
# Requisitos: bash 4+, adb, awk (gawk/mawk/busybox), sed, grep, sort, tar. Windows: Git Bash o WSL. Sin root.
set -u
ADB_BIN="${ADB:-adb}"
VERSION="1.0"
ERR_RE='inaccessible or not found|: not found|Unknown command|Can.t find service|No such file|^Error:|Exception occurred|unknown option|Permission Denial|Segmentation|Aborted|^usage:'
TIMEOUT_BIN="$(command -v timeout 2>/dev/null || true)"
TAB="$(printf '\t')"

HARD_PROTECTED=" android com.android.shell "
PROTECTED_BASE=" com.android.phone com.android.server.telecom com.android.providers.settings com.android.providers.telephony
 com.android.providers.media com.android.providers.media.module com.android.providers.contacts com.android.providers.downloads
 com.android.systemui com.android.settings com.android.bluetooth com.android.nfc com.android.se com.android.networkstack
 com.android.networkstack.tethering com.android.permissioncontroller com.google.android.permissioncontroller
 com.android.packageinstaller com.google.android.packageinstaller com.android.keychain com.android.inputdevices
 com.android.location.fused com.google.android.gms com.google.android.gsf com.android.mms.service com.android.certinstaller
 com.android.companiondevicemanager com.android.intentresolver com.android.cellbroadcastreceiver com.android.cellbroadcastservice
 com.android.cellbroadcastreceiver.module com.android.carrierconfig com.google.android.apps.wearable.settings
 com.google.android.apps.wearable.systemui com.google.wear.services com.google.android.tvlauncher
 com.google.android.leanbacklauncher com.google.android.tv.provision "
PROTECTED_BASE=" $(echo $PROTECTED_BASE) "
ROLES="HOME DIALER SMS ASSISTANT BROWSER EMERGENCY CALL_REDIRECTION CALL_SCREENING SYSTEM_WELLBEING SYSTEM_GALLERY SYSTEM_ACTIVITY_RECOGNIZER NOTES"
SETTINGS_RE='^[^=]*(animation_scale|animator_duration|ambient|doze|screensaver|location_mode|nfc|assistant|voice|user_setup|provisioned|adb_|development|stay_on|sleep|screen_off|wifi_on|bluetooth_on|mobile_data|airplane|accessibility|notification_listener|input_method|wear_|cw_|clockwork|leanback|package_verifier|install_non_market|unknown_sources|usb_|auto_time|private_dns|low_power|battery_saver|adaptive|app_standby|background_|default_|tv_)[^=]*='

die() { echo "[!] $*" >&2; exit 1; }
log() { printf '%s\n' "$*"; }

# ------------------------------------------------------------------------------------------ ADB
ADB=("$ADB_BIN")
adbq() { "${ADB[@]}" "$@" </dev/null 2>&1 | tr -d '\r'; }                  # adb genérico, sin CR
sh_() { "${ADB[@]}" shell "$1" </dev/null 2>&1 | tr -d '\r'; }              # shell, 1 cadena
run_to() { local to="$1" c="$2"
  if [ -n "$TIMEOUT_BIN" ]; then "$TIMEOUT_BIN" "$to" "${ADB[@]}" shell "$c" </dev/null 2>&1 | tr -d '\r'
  else sh_ "$c"; fi; }

pick_serial() {  # usa $SERIAL y $CONNECT
  command -v "$ADB_BIN" >/dev/null 2>&1 || die "No encuentro 'adb' (defínelo con ADB=/ruta/adb)."
  [ -n "${CONNECT:-}" ] && "$ADB_BIN" connect "$CONNECT" >/dev/null 2>&1
  if [ -z "${SERIAL:-}" ]; then
    local list n; list="$("$ADB_BIN" devices 2>&1 | tr -d '\r' | awk -F'\t' '$2=="device"{print $1}')"
    n=$(printf '%s\n' "$list" | grep -c .)
    [ "$n" -eq 0 ] && die "Ningún dispositivo listo (¿autorizaste la clave RSA / depuración inalámbrica?)."
    [ "$n" -gt 1 ] && die "Varios dispositivos; usa -s SERIAL:"$'\n'"$list"
    SERIAL="$list"
  fi
  ADB=("$ADB_BIN" -s "$SERIAL")
}

# ------------------------------------------------------------------------------------------ prompt/leyenda
write_prompt() { cat <<'EOF'
# TAREA PARA LA IA
Eres un experto en Android (AOSP, skins de fabricante, Wear OS, Android TV/Google TV, Automotive). Con los datos de este
informe decide qué paquetes de ESTE dispositivo se pueden quitar, deshabilitar o restringir para ganar rendimiento, RAM,
batería y privacidad SIN romperlo. El acceso es ADB sin root (usuario shell): solo `pm disable-user --user 0`,
`pm uninstall -k --user 0` (reversibles) y `cmd appops` son viables.

## Reglas
1. No inventes. Si no reconoces un paquete y nombre/partición/permisos no bastan, marca UNSURE e indica cómo averiguarlo
   (buscar el nombre del paquete, comprobar versión/fabricante). Si tienes búsqueda web, úsala para los desconocidos.
2. Antes de decidir, haz UNA sola ronda de preguntas sobre el uso real (según el tipo de dispositivo: SIM/LTE/eSIM,
   llamadas/SMS, pagos NFC, salud/fitness, cuenta del fabricante, Google Play/GMS, casting/Chromecast, asistente de voz,
   mandos/CEC, apps de operador, cámaras...). Si el usuario no responde, usa criterio conservador.
3. `hint=core` (rol HOME/DIALER/EMERGENCY, launcher, teclado activo, admin de dispositivo, overlays, UID radio/nfc/bluetooth
   y lista de protegidos) NO se propone quitar salvo petición expresa y avisando del riesgo. `hint=check` (otros roles como
   SMS/ASSISTANT/BROWSER, A11Y, NLS, PERSISTENT, UID system compartido, apex...) exige pregunta al usuario y/o lote tardío.
   Los overlays (OVERLAY), apex y paquetes de chipset (qualcomm, mediatek, qti, codeaurora) suelen ser hardware/telefonía.
4. Prefiere DISABLE a UNINSTALL. Para apps necesarias pero que consumen en segundo plano usa RESTRICT (appops).
5. Ordena en lotes de 5-10 paquetes por riesgo creciente (lote 1 = lo más seguro) y declara dependencias
   ("si quitas X, mantén/quita Y"). Un paquete con UID compartido con otros críticos es de riesgo alto.
6. Usa los datos: pss_mb (RAM real), bg_mah (batería estimada en la ventana medida), procs/svcs/fgs (procesos y servicios
   vivos), boot (se arranca solo), usage_last (último uso si existe), perms (permisos sensibles concedidos).
7. Cada propuesta debe justificar el beneficio y el riesgo en <=15 palabras.

## Formato de salida OBLIGATORIO
A) Resumen del dispositivo y estrategia (máx. 10 líneas).
B) Preguntas necesarias. Si faltan datos de uso, pregunta ANTES de generar el script y espera respuesta.
C) Tabla de decisiones para todos los paquetes con hint distinto de core:
   package | acción (KEEP|DISABLE|UNINSTALL|RESTRICT|UNSURE) | lote (1..N) | riesgo (low|med|high) | motivo (<=15 palabras)
D) UN script bash completo y ejecutable, `debloat_<modelo>.sh`, en un único bloque de código, que cumpla:
   - Solo bash + adb + utilidades POSIX. Sin root, sin dependencias externas.
   - Cabecera con el modelo/build para el que se generó y comprobación al inicio (ro.product.model y
     ro.build.display.id) que aborta si no coinciden (con opción --force-device para saltarla).
   - Opciones: -s SERIAL; simulación por defecto y --run para ejecutar; --batch N; --yes; --rollback FICHERO.
   - Antes de tocar nada: snapshot (`pm list packages -u -f` y `-d`) en una carpeta con fecha y un rollback.txt con un
     comando de reversión por línea; el subcomando --rollback lo ejecuta.
   - Lotes ordenados de menor a mayor riesgo. Entre lotes: comprobar que adb responde, que el proceso del launcher sigue
     vivo y `logcat -d -b crash`; pausa de confirmación (salvo --yes).
   - Por paquete: comprobar que existe (`pm list packages -u`) y saltar si ya está deshabilitado. DISABLE =
     `pm disable-user --user 0 PKG` (+ `am force-stop`), reversión `pm enable PKG`. UNINSTALL = `pm uninstall -k --user 0 PKG`,
     reversión `cmd package install-existing PKG`. RESTRICT = `cmd appops set PKG RUN_ANY_IN_BACKGROUND ignore`,
     reversión `... default`. Si un método no existe en esta versión de Android, usa la alternativa compatible.
   - Lista de protegidos embebida (todo hint=core, launcher, teclado activo, `android`, `com.android.shell`): el script se
     niega a tocarlos aunque aparezcan en las listas.
   - Cada paquete con un comentario de una línea (motivo y riesgo). Datos del informe, no suposiciones.
E) Qué comprobar tras cada lote y qué paquete reactivar si algo falla.
EOF
}
write_legend() { cat <<'EOF'
## Leyenda de columnas (packages CSV)
package · label (nombre visible si se obtuvo; vacío si no) · part (partición: system/priv-app, product/app, vendor/app,
system_ext/app, apex, data = instalada por usuario; "(upd)" = app de sistema actualizada, se muestra su partición original)
· state (default|enabled|disabled|disabled_user|disabled_until_used|removed) · uid (<10000 = UID de sistema compartido;
>=10000 app normal) · ver · installer (quién la instaló) · pss_mb (RAM PSS de sus procesos ahora) · bg_mah (consumo estimado
de batería en la ventana medida, repartido si el UID es compartido) · procs (procesos vivos) · svcs (servicios en ejecución)
· fgs (de ellos, en primer plano) · boot (1 = recibe BOOT_COMPLETED) · launch (1 = icono lanzable) · usage_last (último uso,
si el dispositivo lo expone) · signals · perms (permisos sensibles concedidos; BOOTPERM/NET/SAW = permisos solicitados)
· hint (core = crítico; check = revisar con cuidado; free = candidato razonable).
Signals: ROLE:x (titular de rol), HOME, IME, ADMIN, A11Y, NLS (listener de notificaciones), OVERLAY (RRO), APEX,
PERSISTENT, SYSUID:nombre, SHARED:nombre (sharedUserId), DOZEWL (whitelist de ahorro), UPDATED_SYS (app de sistema
actualizada), USER (instalada por el usuario), DISABLED, STOPPED, RUNNING, UIDSHAREn (n paquetes comparten UID).
EOF
}

# ------------------------------------------------------------------------------------------ programas awk
write_awk() {
cat > "$W/pm.awk" <<'AWK'
/^package:/ { line=substr($0,9); n=split(line,f," "); e=f[1]; i=0
  for(k=length(e);k>0;k--) if(substr(e,k,1)=="="){i=k;break}
  if(i){path=substr(e,1,i-1);name=substr(e,i+1)} else {path="";name=e}
  vc="";uid=""
  for(k=2;k<=n;k++){ if(f[k]~/^versionCode:/)vc=substr(f[k],13); if(f[k]~/^uid:/)uid=substr(f[k],5) }
  print name "\t" path "\t" vc "\t" uid }
AWK
cat > "$W/dp.awk" <<'AWK'
BEGIN{ nt=12
 tk[1]="LOC";tv[1]="LOCATION"; tk[2]="CAM";tv[2]="CAMERA"; tk[3]="MIC";tv[3]="RECORD_AUDIO"; tk[4]="SMS";tv[4]="_SMS"
 tk[5]="CONTACTS";tv[5]="_CONTACTS"; tk[6]="PHONE";tv[6]="READ_PHONE_STATE"; tk[7]="CALLLOG";tv[7]="CALL_LOG"
 tk[8]="BT";tv[8]="BLUETOOTH_"; tk[9]="STORAGE";tv[9]="EXTERNAL_STORAGE"; tk[10]="SENS";tv[10]="BODY_SENSORS"
 tk[11]="ACTREC";tv[11]="ACTIVITY_RECOGNITION"; tk[12]="NEARBY";tv[12]="NEARBY_" ; name="" }
function clear_(){ uid="";ver="";vc="";inst="";sysf="";pers=0;st="";instd="true";stop="false";shared="";code=""
  sect="";sectind=0; split("",req); split("",gr) }
function flush(   k,i,tags,hit){ if(name=="")return
  tags=""
  for(i=1;i<=nt;i++){ hit=0; for(k in gr) if(index(k,tv[i])){hit=1;break}; if(hit)tags=tags (tags==""?"":"+") tk[i] }
  for(k in gr) if(index(k,"SYSTEM_ALERT_WINDOW")){tags=tags (tags==""?"":"+") "SAW";break}
  for(k in req){ if(index(k,"SYSTEM_ALERT_WINDOW") && !index(tags,"SAW"))tags=tags (tags==""?"":"+") "SAW"; if(index(k,"RECEIVE_BOOT_COMPLETED"))tags=tags (tags==""?"":"+") "BOOTPERM"; if(k ~ /permission\.INTERNET$/)tags=tags (tags==""?"":"+") "NET" }
  print name "\t" sc "\t" uid "\t" ver "\t" vc "\t" inst "\t" sysf "\t" pers "\t" st "\t" instd "\t" stop "\t" shared "\t" code "\t" tags
  name="" }
/^[^ ]/ { flush(); sec=$0; sub(/:.*/,"",sec); insec=(sec=="Packages"||sec=="Hidden system packages"); next }
!insec { next }
/^  Package \[/ { flush(); name=$0; sub(/^  Package \[/,"",name); sub(/\].*/,"",name); sc=(sec=="Packages")?"P":"H"; clear_(); next }
name=="" { next }
{ ind=match($0,/[^ ]/)-1; s=substr($0,ind+1)
  if(sect!=""){ if(ind>sectind){
      if(sect=="req"){ p=s; sub(/:.*/,"",p); req[p]=1 }
      else if(s ~ /: granted=true/){ p=s; sub(/:.*/,"",p); gr[p]=1 }
      next } else sect="" }
  if(s ~ /^requested permissions:/){sect="req";sectind=ind;next}
  if(s ~ /^install permissions:/){sect="inst";sectind=ind;next}
  if(s ~ /^runtime permissions:/){sect="rt";sectind=ind;next}
  if(s ~ /^(userId|appId)=/ && uid==""){ v=s; sub(/^[A-Za-z]+=/,"",v); sub(/[^0-9].*/,"",v); uid=v }
  else if(s ~ /^codePath=/){ code=substr(s,10) }
  else if(s ~ /^versionName=/){ ver=substr(s,13); sub(/ .*/,"",ver) }
  else if(s ~ /^versionCode=/){ vc=s; sub(/^versionCode=/,"",vc); sub(/ .*/,"",vc) }
  else if(s ~ /^installerPackageName=/){ inst=substr(s,22) }
  else if(s ~ /^(pkgFlags|flags)=\[/ && sysf==""){ fl=" " s " "; sysf=(index(fl," SYSTEM ")?"1":"0"); if(index(fl," PERSISTENT "))pers=1 }
  else if(s ~ /^sharedUser=SharedUserSetting/){ v=s; sub(/^sharedUser=SharedUserSetting\{[0-9a-f]+ /,"",v); sub(/\/[0-9]+\}.*/,"",v); sub(/^android\.uid\./,"",v); shared=v }
  else if(s ~ /^User 0:/){ if(match(s,/enabled=[0-9]/))st=substr(s,RSTART+8,1); if(index(s,"installed=false"))instd="false"; if(index(s,"stopped=true"))stop="true" }
}
END{ flush() }
AWK
cat > "$W/ps.awk" <<'AWK'
NR==1 { for(i=1;i<=NF;i++){h=toupper($i); if(h=="RSS")ir=i; if(h=="NAME"||h=="COMMAND"||h=="CMD")inm=i}; nh=NF; if(!inm)inm=NF; next }
{ if(NF<nh) next; name=$inm; sub(/:.*/,"",name); if(name !~ /\./) next; c[name]++; r[name]+=(ir?$ir+0:0) }
END{ for(n in c) print n "\t" c[n] "\t" r[n] }
AWK
cat > "$W/pss.awk" <<'AWK'
/Total PSS by process:/ {on=1; next}
/Total PSS by OOM|Total PSS by category/ {on=0}
on && /\(pid/ { k=$0; sub(/^[ \t]*/,"",k); amt=k; sub(/[ \t]*(K|kB)[^:]*:.*/,"",amt); gsub(/[.,]/,"",amt)
  rest=k; sub(/^[^:]*: /,"",rest); nm=rest; sub(/ \(pid.*/,"",nm); sub(/:.*/,"",nm); s[nm]+=amt }
END{ for(n in s) print n "\t" s[n] }
AWK
cat > "$W/power.awk" <<'AWK'
/Estimated power use \(mAh\):/ {on=1; next}
on && /^[ \t]*$/ {on=0}
on && /Capacity:/ { c=$0; sub(/^[ \t]*/,"",c); print "C\t" c }
on && /^[ \t]+(UID|Uid) / { t=$2; sub(/:$/,"",t); v=$3; u=""
  if(t ~ /^[0-9]+$/)u=t; else if(t ~ /^u0a[0-9]+$/)u=10000+substr(t,4); else if(t ~ /^u0s[0-9]+$/)u=substr(t,4)
  if(u!="")a[u]+=v }
on && /apps:/ && !/^[ \t]+(UID|Uid) / { g=$0; sub(/^[ \t]*/,"",g); print "G\t" substr(g,1,90) }
END{ for(u in a) print "U\t" u "\t" a[u] }
AWK
cat > "$W/svc.awk" <<'AWK'
/ServiceRecord\{/ { cur=""
  if(match($0,/ServiceRecord\{[0-9a-f]+ u[0-9]+ [A-Za-z0-9_.]+\//)){ s=substr($0,RSTART,RLENGTH); split(s,a," ")
    if(a[2]=="u0"){ p=a[3]; sub(/\/$/,"",p); cur=p; c[p]++ } }
  next }
cur!="" && /isForeground=true/ { f[cur]++ }
END{ for(p in c) print p "\t" c[p] "\t" (f[p]+0) }
AWK
cat > "$W/usage.awk" <<'AWK'
{ if(match($0,/package=[A-Za-z0-9_.]+/)){ p=substr($0,RSTART+8,RLENGTH-8)
    if(match($0,/lastTimeUsed="?[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][ T][0-9:]+/)){ v=substr($0,RSTART,RLENGTH); sub(/lastTimeUsed="?/,"",v)
      if(v ~ /^1970/) next; if(v>l[p]) l[p]=v } } }
END{ for(p in l) print p "\t" l[p] }
AWK
cat > "$W/doze.awk" <<'AWK'
/^(system|user|system-excidle|except-idle)[a-z-]*,[A-Za-z0-9_.]+,[0-9]+/ { split($0,a,","); print a[2]; next }
/^[ \t]*Whitelist.*:[ \t]*$/ { on=1; next }
on && /^[ \t]+[A-Za-z0-9_.]+[ \t]*$/ { gsub(/[ \t]/,""); print; next }
on { on=0 }
AWK
cat > "$W/ip.awk" <<'AWK'
{ line=$0; out=""
  while (match(line,/[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) { pre=substr(line,1,RSTART-1); m=substr(line,RSTART,RLENGTH); post=substr(line,RSTART+RLENGTH)
    pc=substr(pre,length(pre),1); nc=substr(post,1,1); nn=substr(post,1,2)
    ok=(pc !~ /[A-Za-z0-9._]/) && (nc !~ /[A-Za-z0-9_]/) && (nn !~ /^\.[0-9]/)
    if(ok){ split(m,o,"."); good=(o[1]<=255&&o[2]<=255&&o[3]<=255&&o[4]<=255)
      priv=(o[1]==10||o[1]==127||o[1]==0||(o[1]==192&&o[2]==168)||(o[1]==172&&o[2]>=16&&o[2]<=31)||(o[1]==169&&o[2]==254))
      if(good&&!priv) m="<IP>" }
    out=out pre m; line=post }
  print out line }
AWK
cat > "$W/join.awk" <<'AWK'
BEGIN{ FS="\t"
  su[1000]="system"; su[1001]="radio"; su[1002]="bluetooth"; su[1010]="wifi"; su[1013]="media"; su[1019]="drm"; su[1021]="gps"
  su[1027]="nfc"; su[1036]="log"; su[1041]="audioserver"; su[1047]="cameraserver"; su[1068]="secure_element"; su[1073]="network_stack"; su[2000]="shell"
  np=split(PROT,pl," "); for(i=1;i<=np;i++) prot[pl[i]]=1 }
FNR==1 { ft="" ; if(FILENAME==F_pm)ft="pm"; else if(FILENAME==F_dp)ft="dp"; else if(FILENAME==F_ps)ft="ps"; else if(FILENAME==F_pss)ft="pss"
  else if(FILENAME==F_mah)ft="mah"; else if(FILENAME==F_svc)ft="svc"; else if(FILENAME==F_usage)ft="usage"; else if(FILENAME==F_launch)ft="launch"
  else if(FILENAME==F_boot)ft="boot"; else if(FILENAME==F_doze)ft="doze"; else if(FILENAME==F_ovl)ft="ovl"; else if(FILENAME==F_third)ft="third"
  else if(FILENAME==F_dis)ft="dis"; else if(FILENAME==F_roles)ft="roles"; else if(FILENAME==F_misc)ft="misc"; else if(FILENAME==F_lab)ft="lab" }
ft=="pm"    { pmp[$1]=$2; pmvc[$1]=$3; pmuid[$1]=$4; names[$1]=1; next }
ft=="dp"    { n=$1; names[n]=1; if($2=="H"){ hid[n]=1; hcode[n]=$13; next }
              hasdp[n]=1; duid[n]=$3; dver[n]=$4; dvc[n]=$5; dinst[n]=$6; dsys[n]=$7; dpers[n]=$8; dst[n]=$9; dinstd[n]=$10; dstop[n]=$11; dshared[n]=$12; dcode[n]=$13; dtags[n]=$14; next }
ft=="ps"    { procs[$1]=$2; next }
ft=="pss"   { pss[$1]=$2; next }
ft=="mah"   { mah[$1]=$2; next }
ft=="svc"   { svc[$1]=$2; fgs[$1]=$3; next }
ft=="usage" { last[$1]=$2; next }
ft=="launch"{ launch[$1]=1; next }
ft=="boot"  { boot[$1]=1; next }
ft=="doze"  { doze[$1]=1; next }
ft=="ovl"   { ovl[$1]=1; next }
ft=="third" { third[$1]=1; next }
ft=="dis"   { dis[$1]=1; next }
ft=="roles" { role[$2]=role[$2] " " $1; next }
ft=="misc"  { if($1=="home")home=$2; else if($1=="ime")ime=$2; else if($1=="admin")adm[$2]=1; else if($1=="a11y")a11y[$2]=1; else if($1=="nls")nls[$2]=1; next }
ft=="lab"   { lab[$1]=$2; next }
function partof(c,   pp,k){ if(c=="")return ""; if(c ~ /^\/data\//)return "data"; k=split(c,pp,"/"); if(pp[2]=="apex")return "apex"; return (k>2)?pp[2] "/" pp[3]:pp[2] }
function q(x){ if(x ~ /[",]/){ gsub(/"/,"\"\"",x); return "\"" x "\"" } return x }
function add(t){ sig=sig (sig==""?"":" ") t }
END{
  for(n in names){ u=(hasdp[n]&&duid[n]!="")?duid[n]:pmuid[n]; U[n]=u; if(u!="")ucnt[u]++ }
  for(n in names){
    u=U[n]; un=(u ~ /^[0-9]+$/)?u+0:-1
    code=hasdp[n]?dcode[n]:""; if(code=="")code=pmp[n]; sub(/\/[^\/]*\.apk$/,"",code); part=partof(code)
    if(hid[n]){ c2=hcode[n]; sub(/\/[^\/]*\.apk$/,"",c2); if(c2!="")part=partof(c2); part=part "(upd)" }
    sysapp=(hasdp[n] && dsys[n]=="1") || ((!hasdp[n] || dsys[n]=="") && !(n in third))
    st=dst[n]; state=(st=="1")?"enabled":(st=="2")?"disabled":(st=="3")?"disabled_user":(st=="4")?"disabled_until_used":"default"
    if((n in dis) && (state=="default"||state=="enabled"))state="disabled_user"
    if(hasdp[n] && dinstd[n]=="false")state="removed"
    sig=""; strong=0; mid=0
    nr=split(role[n],rr," "); for(i=1;i<=nr;i++){ add("ROLE:" rr[i]); mid=1; if(rr[i]=="HOME"||rr[i]=="DIALER"||rr[i]=="EMERGENCY")strong=1 }
    if(n==home){add("HOME");strong=1}
    if(n==ime){add("IME");strong=1}
    if(n in adm){add("ADMIN");strong=1}
    if(n in a11y){add("A11Y");mid=1}
    if(n in nls){add("NLS");mid=1}
    if(n in ovl){add("OVERLAY");strong=1}
    if(part ~ /^apex/){add("APEX");mid=1}
    if(hasdp[n] && dpers[n]==1){add("PERSISTENT");mid=1}
    if(un>=0 && un<10000){ if(un in su){ add("SYSUID:" su[un]); if(su[un]=="radio"||su[un]=="nfc"||su[un]=="bluetooth"||su[un]=="network_stack"||su[un]=="secure_element")strong=1 } else add("SYSUID:" un); mid=1 }
    if(hasdp[n] && dshared[n]!="" && !(un in su)){ add("SHARED:" dshared[n]); mid=1 }
    if(n in doze){add("DOZEWL");mid=1}
    if(hid[n])add("UPDATED_SYS")
    if(!sysapp)add("USER")
    if(state ~ /^disabled/)add("DISABLED")
    if(hasdp[n] && dstop[n]=="true")add("STOPPED")
    if(n in procs)add("RUNNING")
    if(index(" " HARDP PROT " "," " n " ")) strong=1
    if(un>=0 && (u in mah)){ share=ucnt[u]; bg=sprintf("%.2f",mah[u]/share); if(share>1)add("UIDSHARE" share); print bg "\t" n > F_top } else bg=""
    hint=strong?"core":(mid?"check":"free")
    inst=dinst[n]; if(inst=="null")inst=""
    ver=dver[n]; if(ver=="")ver=""; ver=substr(ver,1,18)
    psmb=(n in pss)?sprintf("%.1f",pss[n]/1024):""
    grp=(!sysapp)?0:(hid[n]?1:2)
    line=q(n) "," q(lab[n]) "," q(part) "," state "," u "," q(ver) "," q(inst) "," psmb "," bg "," procs[n] "," svc[n] "," ((fgs[n]+0)>0?fgs[n]:"") "," ((n in boot)?1:"") "," ((n in launch)?1:"") "," last[n] "," q(sig) "," dtags[n] "," hint
    print grp "\t" ((n in pss)?pss[n]:0) "\t" line
  }
}
AWK
}

# ------------------------------------------------------------------------------------------ helpers de recogida
DIAG=()
grab() {  # grab NOMBRE TIMEOUT cmd1 [cmd2...]  -> $W/NOMBRE.txt (primera alternativa válida)
  local name="$1" to="$2" f c; shift 2; f="$W/$name.txt"
  for c in "$@"; do
    run_to "$to" "$c" > "$f.tmp"
    if [ -s "$f.tmp" ] && ! head -c 500 "$f.tmp" | grep -Eiq "$ERR_RE"; then
      mv "$f.tmp" "$f"; printf '    %-26s %s KB\n' "$name" "$(( ($(wc -c < "$f") + 1023) / 1024 ))"; return 0
    fi
  done
  rm -f "$f.tmp"; : > "$f"; DIAG+=("SIN DATOS $name (probado: $*)"); printf '    %-26s (sin datos)\n' "$name"; return 1
}
gp() { grep -F -m1 "[$1]: [" "$W/getprop.txt" 2>/dev/null | sed -E 's/^\[[^]]*\]: \[(.*)\]$/\1/'; }
comps() { grep -oE '[A-Za-z0-9_.]+/[A-Za-z0-9_.$]+' "$1" 2>/dev/null | cut -d/ -f1 | sort -u; }
home_of() { local t="$1" p; p="$(grep -oE '^[[:space:]]*[A-Za-z0-9_.]+/[A-Za-z0-9_.$]+' "$t" 2>/dev/null | tail -1 | tr -d ' \t' | cut -d/ -f1)"
  [ -z "$p" ] && p="$(grep -oE 'packageName=[A-Za-z0-9_.]+' "$t" 2>/dev/null | tail -1 | cut -d= -f2)"; printf '%s' "$p"; }

redact_file() {  # $1 fichero; $2 = ips (1/0)
  local f="$1" s
  [ "$REDACT" = 1 ] || return 0
  for s in "${SECRETS[@]:-}"; do [ -n "$s" ] && [ "${#s}" -ge 6 ] && sed -i "s/$(printf '%s' "$s" | sed 's/[][\.*^$/]/\\&/g')/<SERIAL>/g" "$f"; done
  sed -i -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/XX:XX:XX:XX:XX:XX/g; s/[A-Za-z0-9._+-]+@[A-Za-z0-9-]+\.[A-Za-z]{2,}/<EMAIL>/g; s/(^|[^0-9A-Za-z.])[0-9]{15,17}($|[^0-9A-Za-z.])/\1<NUM>\2/g; s/(android_id[=: ]+)[0-9a-f]{12,16}/\1<ID>/gI' "$f"
  if [ "${2:-0}" = 1 ]; then awk -f "$W/ip.awk" "$f" > "$f.ip" && mv "$f.ip" "$f"; fi
}

# ------------------------------------------------------------------------------------------ collect
cmd_collect() {
  pick_serial
  W="$(mktemp -d "${TMPDIR:-/tmp}/andump.XXXXXX")"; trap 'rm -rf "$W"' EXIT
  write_awk
  log "[*] Dispositivo conectado. Recogiendo datos (1-3 min)..."
  local T0=$SECONDS
  grab getprop 60 "getprop"
  grab features 60 "pm list features"
  grab users 30 "pm list users"
  grab pm_list_all 120 "pm list packages -f -U -u --show-versioncode" "pm list packages -f -u --show-versioncode" "pm list packages -f -u" "pm list packages -f"
  grab pm_list_disabled 60 "pm list packages -d"
  grab pm_list_third 60 "pm list packages -3"
  grab pm_list_system 60 "pm list packages -s"
  grab dumpsys_package 420 "dumpsys package"
  grab ps 60 "ps -A -o PID,PPID,USER,RSS,VSZ,NAME" "ps -A" "ps"
  grab dumpsys_meminfo 300 "dumpsys meminfo"
  grab proc_meminfo 30 "cat /proc/meminfo"
  grab dumpsys_batterystats 420 "dumpsys batterystats"
  grab dumpsys_deviceidle 60 "dumpsys deviceidle whitelist" "dumpsys deviceidle"
  grab dumpsys_services 300 "dumpsys activity services"
  grab dumpsys_usagestats 300 "dumpsys usagestats"
  grab df 30 "df -h" "df"
  { run_to 60 "cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER"
    run_to 60 "cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.LEANBACK_LAUNCHER"
    run_to 60 "cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.CAR_LAUNCHER"; } > "$W/launchers.txt"
  { run_to 60 "cmd package query-receivers --brief -a android.intent.action.BOOT_COMPLETED"
    run_to 60 "cmd package query-receivers --brief -a android.intent.action.LOCKED_BOOT_COMPLETED"; } > "$W/boot_receivers.txt"
  grep -Eiq "$ERR_RE" "$W/launchers.txt" && DIAG+=("launchers: query-activities no soportado en esta versión")
  grab home_activity 60 "cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME" "pm resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME"
  grab overlays 60 "cmd overlay list"
  grab device_policy 60 "dumpsys device_policy"
  local ime a11y nls assist r o
  ime="$(sh_ 'settings get secure default_input_method' | head -1)"
  a11y="$(sh_ 'settings get secure enabled_accessibility_services' | head -1)"
  nls="$(sh_ 'settings get secure enabled_notification_listeners' | head -1)"
  assist="$(sh_ 'settings get secure assistant' | head -1)"
  : > "$W/roles.tsv"
  for r in $ROLES; do
    o="$(sh_ "cmd role get-role-holders android.app.role.$r" | head -1 | tr -d ' ')"
    if [ -n "$o" ] && ! printf '%s' "${o:0:300}" | grep -Eiq "$ERR_RE"; then
      printf '%s' "$o" | tr ';,' '\n\n' | grep -E '^[A-Za-z0-9_.]+$' | while read -r p; do printf '%s\t%s\n' "$r" "$p"; done >> "$W/roles.tsv"
    fi
  done
  sh_ 'id; su -c id 2>&1; getenforce; uname -a' > "$W/id_root.txt"
  : > "$W/settings_subset.txt"
  for o in global secure system; do sh_ "settings list $o" | grep -E "$SETTINGS_RE" | grep -viE 'android_id|bluetooth_address|^[^=]*(mac|serial)' | sed "s#^#$o/#" >> "$W/settings_subset.txt"; done
  if [ "$RAW" = full ]; then
    grab dumpsys_jobscheduler 200 "dumpsys jobscheduler"; grab dumpsys_alarm 200 "dumpsys alarm"
    grab procstats_24h 200 "dumpsys procstats --hours 24"; grab dumpsys_telephony 60 "dumpsys telephony.registry"
  fi
  if [ "$LOGS" = 1 ]; then grab logcat_crash 60 "logcat -d -b crash"; grab logcat_tail 60 "logcat -d -t 3000"; fi

  # ---------------- análisis
  log "[*] Analizando..."
  awk -f "$W/pm.awk" "$W/pm_list_all.txt" > "$W/pm.tsv"
  awk -f "$W/dp.awk" "$W/dumpsys_package.txt" > "$W/dp.tsv"
  awk -f "$W/ps.awk" "$W/ps.txt" > "$W/ps.tsv"
  awk -f "$W/pss.awk" "$W/dumpsys_meminfo.txt" > "$W/pss.tsv"
  awk -f "$W/power.awk" "$W/dumpsys_batterystats.txt" > "$W/power.out"
  awk -F'\t' '$1=="U"{print $2"\t"$3}' "$W/power.out" > "$W/mah.tsv"
  awk -f "$W/svc.awk" "$W/dumpsys_services.txt" > "$W/svc.tsv"
  awk -f "$W/usage.awk" "$W/dumpsys_usagestats.txt" > "$W/usage.tsv"
  awk -f "$W/doze.awk" "$W/dumpsys_deviceidle.txt" | sort -u > "$W/doze.txt"
  comps "$W/launchers.txt" > "$W/launch.txt"; comps "$W/boot_receivers.txt" > "$W/boot.txt"
  sed -n 's/^\[.\] \([A-Za-z0-9_.]*\).*/\1/p' "$W/overlays.txt" | sort -u > "$W/ovl.txt"
  sed -n 's/^package://p' "$W/pm_list_third.txt" | sort -u > "$W/third.txt"
  sed -n 's/^package://p' "$W/pm_list_disabled.txt" | sort -u > "$W/dis.txt"
  local home_p ime_p; home_p="$(home_of "$W/home_activity.txt")"; ime_p="${ime%%/*}"; [ "$ime" = "null" ] && ime_p=""
  { [ -n "$home_p" ] && printf 'home\t%s\n' "$home_p"; [ -n "$ime_p" ] && printf 'ime\t%s\n' "$ime_p"
    grep -oE 'admin=ComponentInfo\{[A-Za-z0-9_.]+/' "$W/device_policy.txt" | sed 's/.*{//; s#/##' | sort -u | sed 's/^/admin\t/'
    printf '%s' "$a11y" | tr ':' '\n' | grep '/' | cut -d/ -f1 | sort -u | sed 's/^/a11y\t/'
    printf '%s' "$nls" | tr ':' '\n' | grep '/' | cut -d/ -f1 | sort -u | sed 's/^/nls\t/'; } > "$W/misc.tsv"
  : > "$W/labels.tsv"
  [ "$LABELS" = 1 ] && label_pass
  awk -F'\t' -v PROT="$PROTECTED_BASE" -v HARDP="$HARD_PROTECTED" -v F_top="$W/top.tsv" \
      -v F_pm="$W/pm.tsv" -v F_dp="$W/dp.tsv" -v F_ps="$W/ps.tsv" -v F_pss="$W/pss.tsv" -v F_mah="$W/mah.tsv" -v F_svc="$W/svc.tsv" \
      -v F_usage="$W/usage.tsv" -v F_launch="$W/launch.txt" -v F_boot="$W/boot.txt" -v F_doze="$W/doze.txt" -v F_ovl="$W/ovl.txt" \
      -v F_third="$W/third.txt" -v F_dis="$W/dis.txt" -v F_roles="$W/roles.tsv" -v F_misc="$W/misc.tsv" -v F_lab="$W/labels.tsv" \
      -f "$W/join.awk" "$W/pm.tsv" "$W/dp.tsv" "$W/ps.tsv" "$W/pss.tsv" "$W/mah.tsv" "$W/svc.tsv" "$W/usage.tsv" "$W/launch.txt" "$W/boot.txt" \
      "$W/doze.txt" "$W/ovl.txt" "$W/third.txt" "$W/dis.txt" "$W/roles.tsv" "$W/misc.tsv" "$W/labels.tsv" > "$W/rows.raw"
  [ -f "$W/top.tsv" ] || : > "$W/top.tsv"
  LC_ALL=C sort -t "$TAB" -k1,1n -k2,2nr -k3,3 "$W/rows.raw" | cut -f3- > "$W/rows.csv"
  { echo "package,label,part,state,uid,ver,installer,pss_mb,bg_mah,procs,svcs,fgs,boot,launch,usage_last,signals,perms,hint"; cat "$W/rows.csv"; } > "$W/packages.csv"
  local NPK; NPK=$(wc -l < "$W/rows.csv" | tr -d ' ')
  [ "$NPK" -gt 0 ] || die "No se pudo construir la lista de paquetes (¿falló 'pm list packages'?). Revisa los avisos arriba."

  # ---------------- perfil
  local model stamp out chars ff mt ma st sf
  model="$(gp ro.product.model)"; [ -z "$model" ] && model="$(gp ro.product.device)"; [ -z "$model" ] && model=android
  stamp="$(date +%Y%m%d_%H%M%S)"
  out="${OUT:-android_dump_$(printf '%s' "$model" | tr -c 'A-Za-z0-9_-' '_')_$stamp}"
  mkdir -p "$out/raw" || die "No puedo crear $out"
  chars="$(gp ro.build.characteristics)"
  if grep -q 'android.hardware.type.watch' "$W/features.txt" || printf '%s' "$chars" | grep -q watch; then ff="watch (Wear OS)"
  elif grep -q 'android.hardware.type.television\|android.software.leanback' "$W/features.txt" || printf '%s' "$chars" | grep -q tv; then ff="tv (Android TV / Google TV)"
  elif grep -q 'android.hardware.type.automotive' "$W/features.txt"; then ff="automotive"
  elif printf '%s' "$chars" | grep -q tablet; then ff="tablet"
  elif grep -q 'android.hardware.telephony' "$W/features.txt"; then ff="phone"
  else ff="desconocido ($chars)"; fi
  mt="$(awk '/^MemTotal:/{print int($2/1024)}' "$W/proc_meminfo.txt")"; ma="$(awk '/^MemAvailable:/{print int($2/1024)}' "$W/proc_meminfo.txt")"
  st="$(awk '/^SwapTotal:/{print int($2/1024)}' "$W/proc_meminfo.txt")"; sf="$(awk '/^SwapFree:/{print int($2/1024)}' "$W/proc_meminfo.txt")"
  SECRETS=("$(gp ro.serialno)" "$(gp ro.boot.serialno)" "$(gp serialno)" "$(gp ro.boot.hardware.serialno)" "$SERIAL")
  local tob cap
  tob="$(grep -m1 'Time on battery:' "$W/dumpsys_batterystats.txt" | sed -E 's/.*Time on battery: *([^(]*).*/\1/; s/ *$//')"
  cap="$(awk -F'\t' '$1=="C"{print $2; exit}' "$W/power.out")"

  {
    write_prompt
    printf '\n---\n# DATOS DEL DISPOSITIVO\n\n```\n'
    printf 'form_factor: %s\nmanufacturer: %s\nbrand: %s\nmodel: %s\ndevice: %s\n' "$ff" "$(gp ro.product.manufacturer)" "$(gp ro.product.brand)" "$model" "$(gp ro.product.device)"
    printf 'android: %s (SDK %s)\nsecurity_patch: %s\nbuild_id: %s (%s)\nfingerprint: %s\n' "$(gp ro.build.version.release)" "$(gp ro.build.version.sdk)" "$(gp ro.build.version.security_patch)" "$(gp ro.build.display.id)" "$(gp ro.build.type)" "$(gp ro.build.fingerprint)"
    printf 'soc/plataforma: %s (hardware %s)\nabi: %s\nlocale: %s\n' "$(gp ro.soc.model)$(gp ro.board.platform)" "$(gp ro.hardware)" "$(gp ro.product.cpu.abilist)" "$(gp persist.sys.locale)$(gp ro.product.locale)"
    printf 'ram_mb: %s (disponible %s)  swap_mb: %s (libre %s)\n' "$mt" "$ma" "$st" "$sf"
    printf 'bootloader_locked: %s  verified_boot: %s  debuggable: %s  treble: %s  dynamic_partitions: %s\n' "$(gp ro.boot.flash.locked)$(gp ro.boot.vbmeta.device_state)" "$(gp ro.boot.verifiedbootstate)" "$(gp ro.debuggable)" "$(gp ro.treble.enabled)" "$(gp ro.boot.dynamic_partitions)"
    printf 'sim_state: %s  operador: %s\n' "$(gp gsm.sim.state)" "$(gp gsm.operator.alpha)"
    for k in ro.miui.ui.version.name ro.mi.os.version.name ro.build.version.oneui ro.build.version.emui ro.oplus.version.my_product ro.build.version.opporom ro.vivo.os.version ro.build.flyme.version ro.lineage.version; do v="$(gp $k)"; [ -n "$v" ] && printf 'skin %s: %s\n' "$k" "$v"; done
    printf 'acceso: %s\n' "$(grep -q 'uid=0' "$W/id_root.txt" && echo 'su disponible' || echo 'shell sin root')"
    printf 'launcher: %s\nteclado(IME): %s\nasistente: %s\npaquetes: %s\n' "$home_p" "$ime_p" "$assist" "$NPK"
    printf 'roles: %s\n' "$(awk -F'\t' '{r[$1]=r[$1] (r[$1]==""?"":",") $2} END{for(k in r) printf "%s=%s; ", k, r[k]}' "$W/roles.tsv")"
    printf 'ventana_bateria: %s\nbateria: %s\n' "$tob" "$cap"
    printf 'almacenamiento: %s\n' "$(grep -E ' /data$| /data | /storage/emulated' "$W/df.txt" | head -2 | tr -s ' ' | tr '\n' '|')"
    printf '```\n\n## RAM: procesos con más PSS (MB)\n'
    sort -t "$TAB" -k2,2nr "$W/pss.tsv" | head -20 | awk -F'\t' '{printf "%s%s=%.0f", (NR>1?", ":""), $1, $2/1024} END{print ""}'
    if [ -s "$W/top.tsv" ]; then
      printf '\n## Batería: mayores consumos estimados (mAh en la ventana %s; %s)\n' "$tob" "$cap"
      sort -t "$TAB" -k1,1nr "$W/top.tsv" | head -15 | awk -F'\t' '{printf "%s%s=%s", (NR>1?", ":""), $2, $1} END{print ""}'
      G="$(awk -F'\t' '$1=="G"{print $2}' "$W/power.out" | head -12 | tr '\n' '|')"; [ -n "$G" ] && printf 'Global: %s\n' "$G"
    fi
    printf '\n## Ajustes relevantes (subconjunto filtrado)\n```\n'; head -120 "$W/settings_subset.txt"; printf '```\n'
    if [ ${#DIAG[@]} -gt 0 ]; then printf '\n## Avisos de recogida (datos que faltan en este dispositivo)\n'; printf -- '- %s\n' "${DIAG[@]}"; fi
    printf '\n'; write_legend
    printf '\n# PAQUETES (%s)\nOrden: instalados por usuario, sistema actualizado, sistema; dentro, por RAM descendente.\n```csv\n' "$NPK"
    cat "$W/packages.csv"; printf '```\n'
  } > "$out/ai_report.md"
  write_prompt > "$out/prompt.md"
  cp "$W/packages.csv" "$out/packages.csv"
  { echo "android_dump.sh $VERSION  duración: $((SECONDS-T0)) s"; echo; if [ ${#DIAG[@]} -gt 0 ]; then printf '%s\n' "${DIAG[@]}"; else echo "Sin incidencias."; fi; } > "$out/diag.txt"

  # ---------------- raw
  if [ "$RAW" != none ]; then
    local lite=" getprop features users pm_list_all pm_list_disabled pm_list_third pm_list_system ps dumpsys_meminfo proc_meminfo dumpsys_deviceidle df launchers boot_receivers home_activity roles overlays id_root settings_subset " f b
    for f in "$W"/*.txt; do
      b="$(basename "$f" .txt)"
      case "$b" in dumpsys_package|dumpsys_batterystats|dumpsys_usagestats|dumpsys_services|device_policy) [ "$RAW" = full ] || continue;; esac
      [ "$RAW" = lite ] && case "$lite" in *" $b "*) ;; *) continue;; esac
      [ -s "$f" ] || continue
      case "$b" in doze|ovl|third|dis|launch|boot|pm|dp|ps|pss|mah|svc|usage|packages|rows) continue;; esac
      head -c 6291456 "$f" > "$out/raw/$b.txt"
    done
    [ "$RAW" = lite ] && awk '/Estimated power use \(mAh\):/{on=1} on{print} on&&/^[ \t]*$/{exit}' "$W/dumpsys_batterystats.txt" > "$out/raw/batterystats_power.txt"
  fi
  for f in "$out"/ai_report.md "$out"/packages.csv "$out"/prompt.md "$out"/diag.txt; do redact_file "$f" 0; done
  for f in "$out"/raw/*.txt; do [ -f "$f" ] && redact_file "$f" 1; done
  tar czf "$out.tar.gz" "$out"
  command -v zip >/dev/null 2>&1 && zip -qr "$out.zip" "$out"
  local c f2 k2; c=$(awk -F, '{print $NF}' "$W/rows.csv" | sort | uniq -c | awk '{printf "%s=%s ", $2, $1}')
  log ""; log "[+] Paquetes analizados: $NPK  ($c)"
  log "[+] Informe para la IA : $out/ai_report.md  ($(( $(wc -c < "$out/ai_report.md") / 1024 )) KB)  <- súbelo tal cual (basta con este)"
  log "[+] Comprimido completo: $out.tar.gz  ($(( $(wc -c < "$out.tar.gz") / 1024 )) KB)$([ -f "$out.zip" ] && echo "  y $out.zip")"
  [ ${#DIAG[@]} -gt 0 ] && log "[i] ${#DIAG[@]} avisos de recogida (ver diag.txt; la IA los ve en el informe)"
  [ "$REDACT" = 1 ] && log "[i] Redactado: serie, MAC, emails, IPs públicas (en raw/), IDs largos."
}

label_pass() {
  local aapt n=0 loc p path lab apk="$W/x.apk"
  aapt="$(command -v aapt2 2>/dev/null || command -v aapt 2>/dev/null || true)"
  if [ -z "$aapt" ] && [ -n "${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}" ]; then
    aapt="$(find "${ANDROID_HOME:-$ANDROID_SDK_ROOT}/build-tools" \( -name aapt2 -o -name aapt2.exe -o -name aapt -o -name aapt.exe \) 2>/dev/null | sort | tail -1)"
  fi
  [ -z "$aapt" ] && { DIAG+=("--labels: no hay aapt/aapt2; etiquetas omitidas"); log "[!] --labels requiere aapt2 (Android SDK build-tools)."; return; }
  loc="$(gp persist.sys.locale)"; loc="${loc%%-*}"; [ -z "$loc" ] && loc=en
  log "[*] Extrayendo etiquetas (tarda: se descargan los APK)..."
  while IFS=$'\t' read -r p path _; do
    case "$path" in *.apk) ;; *) continue;; esac
    "${ADB[@]}" pull "$path" "$apk" >/dev/null 2>&1 </dev/null || continue
    lab="$("$aapt" dump badging "$apk" 2>/dev/null | sed -n "s/^application-label-$loc[A-Za-z_-]*:'\(.*\)'$/\1/p;s/^application-label:'\(.*\)'$/\1/p" | head -1)"
    [ -n "$lab" ] && { printf '%s\t%s\n' "$p" "$lab" >> "$W/labels.tsv"; n=$((n+1)); }
    rm -f "$apk"
  done < "$W/pm.tsv"
  log "    etiquetas obtenidas: $n"
}

# ------------------------------------------------------------------------------------------ main
usage() { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; }
case "${1:-}" in collect) shift;; -h|--help) usage; exit 0;; apply|rollback) die "Este script solo genera el informe (no modifica el dispositivo). Pásale ai_report.md a la IA y que ella genere el .sh de debloat.";; esac
SERIAL=""; CONNECT=""; OUT=""; RAW=lite; LABELS=0; LOGS=0; REDACT=1; SECRETS=()
while [ $# -gt 0 ]; do
  case "$1" in
    -s) SERIAL="$2"; shift 2;; --connect) CONNECT="$2"; shift 2;; -o) OUT="$2"; shift 2;;
    --raw) RAW="$2"; shift 2;; --labels) LABELS=1; shift;; --logs) LOGS=1; shift;; --no-redact) REDACT=0; shift;;
    -h|--help) usage; exit 0;;
    *) die "Opción desconocida: $1";;
  esac
done
case "$RAW" in none|lite|full) ;; *) die "--raw: none|lite|full";; esac
cmd_collect
