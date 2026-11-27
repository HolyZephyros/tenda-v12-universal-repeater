#!/bin/sh
PATH=/bin:/sbin:/usr/bin:/usr/sbin
export PATH
sleep 10
SF=/var/run/rp_auto.state;PF=/var/run/rp_dhcp.pid;LF=/var/run/rp_dhcp.leases;PE=/var/run/rp_up.env;PP=/var/run/rp_probe.pid;PS=/var/run/rp_probe.sh;M=/bin/mib;E=/bin/ebtables;P="-p 0x0800 --ip-proto 17";N=255.255.255.0
cat >$PS <<'EOF'
#!/bin/sh
case "$1" in bound|renew)
G="";for r in $router;do G=$r;break;done
echo "UP_IP=$ip
UP_MASK=${subnet:-255.255.255.0}
UP_GW=$G
UP_DNS=\"$dns\"" >/var/run/rp_up.env
;;esac
EOF
chmod 755 $PS
gm(){ v=`$M get $1 2>/dev/null`;case "$v" in *=*)echo "${v#*=}";;esac;}
bip(){ ifconfig br0 2>/dev/null|sed -n '/inet addr:/{s/.*inet addr:\([0-9.]*\).*/\1/p;q;}';}
bmk(){ ifconfig br0 2>/dev/null|sed -n '/Mask:/{s/.*Mask:\([0-9.]*\).*/\1/p;q;}';}
sbr(){ ifconfig br0 $1 netmask ${2:-$N} up 2>/dev/null;}
rpen(){ [ "`gm REPEATER_ENABLED1`" = 1 ]||[ "`gm REPEATER_ENABLED2`" = 1 ];}
cvxd(){
AIF="";AB=""
for f in wlan0-vxd wlan1-vxd;do
[ -r /proc/$f/sta_info ]&&grep -q "active: [1-9]" /proc/$f/sta_info 2>/dev/null&&{ AIF=$f;AB=`sed -n '/bssid:/{s/.*bssid:[ 	]*//p;q;}' /proc/$f/mib_bssdesc 2>/dev/null`;return 0;}
done;return 1
}
ebr(){
for f in wlan0-vxd wlan1-vxd;do
$E $1 INPUT -i $f $P --ip-dport 67 -j DROP 2>/dev/null
$E $1 OUTPUT -o $f $P --ip-sport 67 -j DROP 2>/dev/null
$E $1 FORWARD -o $f $P --ip-dport 67 -j DROP 2>/dev/null
$E $1 FORWARD -i $f $P --ip-sport 67 -j DROP 2>/dev/null
done
}
eba(){ ebr -D;ebr -I;/bin/iptables -F dhcp_port_filter 2>/dev/null;}
alive(){ [ -f $PF ]&&kill -0 `cat $PF 2>/dev/null` 2>/dev/null;}
kpid(){ [ -f $1 ]&&{ kill `cat $1 2>/dev/null` 2>/dev/null;rm -f $1;};}
ksu(){ kpid /var/run/udhcpd.pid;killall udhcpd 2>/dev/null;}
drp(){
kpid $PF;ksu;sleep 1;DO=$4,8.8.8.8;[ -n "$5" ]&&[ "$5" != 8.8.8.8 ]&&DO=$5,8.8.8.8
/bin/dnsmasq --port=0 --user=root --interface=br0 --bind-interfaces --dhcp-range=$1,$2,$3,$6 --dhcp-option=3,$4 --dhcp-option=6,$DO --dhcp-leasefile=$LF --pid-file=$PF --no-hosts --no-resolv --dhcp-authoritative >/dev/null 2>&1
}
fb(){
CI=`bip`;[ -z "$CI" ]&&return;CM=`bmk`;[ -z "$CM" ]&&CM=$N;CP=${CI%.*}
eba;drp $CP.201 $CP.248 $CM $CI $CI 2m
echo "STATE=WAIT
TENDA_IP=$CI
UP_GW=$CI
POOL=$CP.201-$CP.248" >$SF
}
cfg(){
rm -f $PE $PP;kpid $PF;ksu;eba
iwpriv $AIF set_mib nat25_disable=0 >/dev/null 2>&1
iwpriv $AIF set_mib dhcp_bcst_disable=0 >/dev/null 2>&1
/bin/udhcpc -i br0 -n -q -p $PP -s $PS >/dev/null 2>&1 &
UP=$!;w=0;while [ $w -lt 8 ]&&[ ! -f $PE ];do kill -0 $UP 2>/dev/null||break;sleep 1;w=`expr $w + 1`;done
kill $UP 2>/dev/null;rm -f $PP
UP_IP="";UP_MASK=$N;UP_GW="";UP_DNS="";[ -f $PE ]&&. $PE
OI=`bip`;[ -z "$OI" ]&&OI=192.168.1.250;OP=${OI%.*}
if [ -z "$UP_GW" ];then
[ "$OI" = $OP.1 ]&&{ sbr $OP.250;sleep 1;}
if ping -c 1 -W 1 $OP.1 >/dev/null 2>&1;then UP_GW=$OP.1
else for c in 192.168.1 192.168.0 192.168.2 192.168.100 10.0.0;do [ "$c" = "$OP" ]&&continue;sbr $c.250;ping -c 1 -W 1 $c.1 >/dev/null 2>&1&&{ UP_GW=$c.1;break;};done;fi
[ -z "$UP_GW" ]&&{ sbr $OI;UP_GW=$OP.1;}
fi
GP=${UP_GW%.*};GL=${UP_GW##*.}
if [ "$OP" = "$GP" ]&&[ "$OI" != "$UP_GW" ];then TI=$OI;elif [ "$GL" = 250 ];then TI=$GP.249;else TI=$GP.250;fi
[ "`bip`" != "$TI" ]&&sbr $TI $UP_MASK
if [ "`gm LAN_IP_ADDR`" != "$TI" ]||[ "`gm DHCP_MODE`" != 0 ];then
$M set LAN_IP_ADDR $TI >/dev/null 2>&1;$M set LAN_SUBNET $UP_MASK >/dev/null 2>&1;$M set DHCP_MODE 0 >/dev/null 2>&1;$M commit cs >/dev/null 2>&1
fi
route del default 2>/dev/null;route add default gw $UP_GW dev br0 2>/dev/null;echo 1 >/proc/sys/net/ipv4/ip_forward 2>/dev/null
FD="";for d in $UP_DNS;do FD=$d;break;done;[ -z "$FD" ]&&FD=$UP_GW
echo "nameserver $FD
nameserver 8.8.8.8" >/var/resolv.conf
drp $GP.201 $GP.248 $UP_MASK $UP_GW $FD 12h
echo "STATE=CONNECTED
IFACE=$AIF
BSSID=$AB
TENDA_IP=$TI
UP_GW=$UP_GW
UP_DNS=$FD
POOL=$GP.201-$GP.248" >$SF
}
LK="";LM="";MS=0
while true;do
if cvxd;then
MS=0;K=$AIF:$AB
if [ "$K" != "$LK" ]||[ "$LM" != C ]||! alive;then cfg;LK=$K;LM=C
else $E -L INPUT 2>/dev/null|grep -q wlan0-vxd||eba;[ -f /var/run/udhcpd.pid ]&&ksu;fi
elif rpen;then
MS=`expr $MS + 1`;[ "$LM" = C ]&&[ $MS -lt 3 ]&&{ sleep 4;continue;}
if [ "$LM" != W ]||! alive;then fb;LM=W;LK="";fi
elif [ -n "$LM" ]||alive;then
kpid $PF;ebr -D;rm -f $SF $PE;LM="";LK="";MS=0
if [ "`gm DHCP_MODE`" = 2 ]&&[ -f /var/udhcpd/udhcpd.conf ];then
[ -f /var/run/udhcpd.pid ]&&kill -0 `cat /var/run/udhcpd.pid 2>/dev/null` 2>/dev/null||/bin/udhcpd -S /var/udhcpd/udhcpd.conf >/dev/null 2>&1 &
fi
fi
sleep 4
done
