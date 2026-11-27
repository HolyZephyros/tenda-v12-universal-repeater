<!DOCTYPE html><html><head><meta charset=utf-8><link href=common/css/reasy-ui.css rel=stylesheet><link href=common/style.css rel=stylesheet><script src=/lang/b28n_async.js></script><script src=share.js></script><title>Universal Repeater</title><style>.c{background:#fff;border:1px solid #ddd;padding:10px 14px;margin-bottom:10px}.c h3{margin:0 0 8px;font-size:15px;border-bottom:1px solid #eee;padding-bottom:4px}.b{padding:2px 6px;border-radius:3px;font-size:12px;font-weight:700;color:#fff}.ok{background:#28a745}.w{background:#f0ad4e}.o{background:#999}.g2{background:#007bff}.g5{background:#6f42c1}.al,.m{padding:8px 10px;font-size:13px;margin-bottom:10px}.mo{background:#e8f8ee;color:#155724}.aw{background:#fff8e6;color:#5c4200}.mi{background:#e8f4fd;color:#0c5460}.me{background:#fdecea;color:#721c24}.m{display:none;margin:8px 0 0}.t{width:100%;border-collapse:collapse;font-size:13px;margin-top:6px}.t th,.t td{border:1px solid #ddd;padding:4px 7px}.sw{max-height:220px;overflow-y:auto;margin-top:6px;display:none}.ub{padding:3px 8px;font-size:12px;cursor:pointer;border:0;background:#ff7d00;color:#fff;border-radius:3px}.ug{background:#888}.ur{background:#d9534f}#ub,#us,#um,#uc,#up{width:230px}</style><script>var wlanMode=[],networkType=[],band=[],ssid_drv=[],channel_drv=[],wep=[],wdsEncrypt=[],meshEncrypt=[],bssid_drv=[],clientnum=[],state_drv=[],wlanDisabled=[],rp_enabled=[],rp_mode=[],rp_encrypt=[],rp_ssid=[],rp_bssid=[],rp_state=[],rp_clientnum=[],mssid_num=0,mssid_disable=[],mssid_ssid_drv=[],mssid_band=[],mssid_bssid_drv=[],mssid_clientnum=[],mssid_wep=[],Band2G5GSupport=0;
<% wlStatus_parm(); %>
var lanIp="<% getInfo("lan-ip"); %>",aps=[];</script></head><body class=bg-gray><div class=page-title>Universal Repeater</div><div class=legend-main style=max-width:860px><div class="al mo" id=al3></div><div class=c><h3><span id=h0>Status</span><span style=float:right><button id=swb class="ub ug" style=margin-right:6px onclick=swB()></button><button id=rfb class="ub ug" onclick=location.reload(1)>Refresh</button></span></h3><table class=t><tr id=sh></tr><tbody id=sb></tbody></table></div><div class=c><h3 id=h1>1. Select Upstream Wi-Fi</h3><button id=bs class="btn btn-normal" onclick=scan()>Scan Wi-Fi</button><span id=si style=margin-left:10px;color:#f90;font-weight:700></span><div id=sw class=sw><table class=t><tr id=th></tr><tbody id=tb></tbody></table></div></div><div class=c><h3 id=h2>2. Connect</h3><div id=fm></div><div class=btn-group><button id=bc class="btn btn-normal" onclick=conn()>Save &amp; Connect</button></div><div id=mg class=m></div></div></div><script src=/common/js/jquery.js></script><script>
var R=new RegExp("<block"+"quote>\\s*<h"+"4>([\\s\\S]*?)<\\/h"+"4>","i"),U="/universalRepeater.asp",F="/boaform/",TR=0;
function gl(){try{return(window.B&&B.getLang&&B.getLang())||(parent&&parent.B&&parent.B.getLang&&parent.B.getLang())||"";}catch(x){return"";}}
function L(en,tr){return TR?tr:en;}
function e(s){return s==null?"":String(s).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");}
function M(t,h){$("#mg").attr("class","m m"+t).html(h).show();}
function sc(){$("#cr,#pr").toggle($("#um").val()!="0");}
function ai(){return Band2G5GSupport==2?0:1;}
function bv(i){var v=i==ai()?+band[0]:0;return v>1?""+(v-1):i?"10":"75";}
function swB(){location.href=F+"formWlanRedirect?wlan_idx="+(1-ai())+"&redirect-url="+U;}
function bd(c,t){return'<span class="b '+c+'">'+e(t)+'</span>';}
function row(a){return"<tr><td>"+a.join("</td><td>")+"</td></tr>";}
function th(a){return"<th>"+a.join("</th><th>")+"</th>";}
function fg(l,h,id){return'<div class=control-group'+(id?' id='+id:'')+'><label class=control-label>'+l+':</label><div class=controls>'+h+'</div></div>';}
function P(u,d,cb){d["submit-url"]=U;$.ajax({url:F+u,type:"POST",data:d,timeout:35000,complete:cb});}
function draw(){
TR=gl()=="tr";
$("#h0").text(L("Status","Durum"));$("#rfb").text(L("Refresh","Yenile"));
$("#h1").text(L("1. Select Upstream Wi-Fi","1. Ağ Seç"));$("#bs").text(L("Scan Wi-Fi","Wi-Fi Tara"));
$("#h2").text(L("2. Connect","2. Bağlan"));$("#bc").text(L("Save & Connect","Kaydet ve Bağlan"));
$("#sh").html(th(TR?["Bant","Mod","Durum","SSID","BSSID","Şifre","Ch","İşlem"]:["Band","Mode","State","SSID","BSSID","Security","Ch","Action"]));
$("#th").html(th(TR?["Bant","SSID","MAC","Güvenlik","dBm","Seç"]:["Band","SSID","MAC","Security","dBm","Pick"]));
$("#fm").html(fg(L("Band","Bant"),"<select id=ub><option value=0>5 GHz<option value=1>2.4 GHz</select>")+fg("SSID","<input id=us maxlength=32>")+fg(L("Security","Güvenlik"),"<select id=um onchange=sc()><option value=4 selected>WPA2-PSK<option value=6>WPA/WPA2<option value=2>WPA-PSK<option value=0>"+L("Open","Açık")+"</select>")+fg(L("Cipher","Şifreleme"),"<select id=uc><option value=aes selected>AES<option value=both>TKIP+AES<option value=tkip>TKIP</select>","cr")+fg(L("Password","Şifre"),"<input type=password id=up maxlength=63><label style=margin-left:8px><input type=checkbox onclick=\"up.type=this.checked?'text':'password'\"> "+L("Show","Göster")+"</label>","pr")+fg(L("Channel","Kanal"),"<label><input type=checkbox id=ac checked> Auto</label>"));
var a=ai(),g=!a,en=rp_enabled[0]==1,st=rp_state[0]||(en?"Scanning":"Disabled"),c1=en?(/connect/i.test(st)?"ok":"w"):"o";
$("#swb").text(g?L("Show 2.4G","2.4G Göster"):L("Show 5G","5G Göster"));
$("#sb").html(row([bd(g?"g5":"g2",g?"5G":"2.4G"),bd(en?"ok":"o",en?L("On","Açık"):L("Off","Kapalı")),bd(c1,st),e(rp_ssid[0]||"-"),e(rp_bssid[0]||"-"),e(rp_encrypt[0]||"-"),e(channel_drv[0]||"-"),en?'<button class="ub ur" onclick=off('+a+')>'+L("Disable","Kapat")+'</button>':"-"]));
$("#ub").val(a);if(en&&rp_ssid[0])$("#us").val(rp_ssid[0]);
$("#al3").html(L("<b>Auto Mode:</b> Pick a Wi-Fi &amp; enter password; IP, Gateway &amp; DHCP configure automatically. Admin IP: ","<b>Otomatik Mod:</b> Ağ seçip şifre girin; IP ve DHCP otomatik ayarlanır. Arayüz: ")+"<b>"+e(lanIp||"192.168.1.250")+"</b>");
$.get("/rp_state.txt?"+Math.random(),function(t){
var kv={},ls=String(t||"").split(/\r?\n/),i,p;
for(i=0;i<ls.length;i++){p=ls[i].indexOf("=");if(p>0)kv[ls[i].slice(0,p)]=ls[i].slice(p+1);}
if(kv.STATE=="CONNECTED")$("#al3").attr("class","al mo").html(L("<b>Auto Mode Active (Wi-Fi &amp; Ethernet Ready)</b> — Gateway: ","<b>Otomatik Mod Aktif (Wi-Fi &amp; Ethernet)</b> — Modem: ")+"<b>"+e(kv.UP_GW)+"</b> | "+L("Pool: ","Havuz: ")+"<b>"+e(kv.POOL)+"</b> | "+L("Admin: ","Arayüz: ")+"<b>"+e(kv.TENDA_IP||lanIp)+"</b>");
else if(kv.STATE=="WAIT")$("#al3").attr("class","al aw").html(L("<b>Waiting for Upstream Wi-Fi</b> (Temp DHCP) | Admin: ","<b>Üst Wi-Fi Bekleniyor</b> (Geçici DHCP) | Arayüz: ")+"<b>"+e(kv.TENDA_IP||lanIp)+"</b>");
});
}
function scan(){
$("#bs").prop("disabled",1);$("#si").text(L("Scanning...","Taranıyor..."));$("#sw").hide();
$.ajax({url:F+"wlanApScanList?"+Math.random(),timeout:25000,success:function(r){
$("#bs").prop("disabled",0);
try{
var d=typeof r=="string"?JSON.parse(r):r,s2=0,i,a,h="";
if(!$.isArray(d))return $("#si").text(L("Error.","Hata."));
for(i=0;i<d.length;i++){a=d[i];if(a.wlanBand==0||/2\.?4/i.test(a.ssid||""))s2=1;a._g=!s2&&a.wlanBand==1;}
d.sort(function(x,y){return y.rssi-x.rssi;});aps=d;
for(i=0;i<d.length;i++){a=d[i];h+=row([bd(a._g?"g5":"g2",a._g?"5G":"2.4G"),"<b>"+e(a.ssid||"-")+"</b>",e(a.mac||""),e((a.security_method||"none")+(a.encrypt?"/"+a.encrypt:"")),e(a.rssi),'<button class=ub onclick=pk('+i+')>'+L("Select","Seç")+'</button>']);}
$("#si").text(d.length+L(" networks"," ağ"));if(d.length){$("#tb").html(h);$("#sw").show();}
}catch(x){$("#si").text(L("Error.","Hata."));}
},error:function(){$("#bs").prop("disabled",0);$("#si").text(L("Timeout.","Zaman aşımı."));}});
}
function pk(i){
var a=aps[i];if(!a)return;
$("#ub").val(a._g?0:1);$("#us").val(a.ssid||"");
var s=String(a.security_method||"").toLowerCase(),c=String(a.encrypt||"aes").toLowerCase();
$("#um").val(!s||s=="none"?0:/wpa-psk\/wpa2|wpa\/wpa2/.test(s)?6:/wpa2/.test(s)?4:/wpa/.test(s)?2:4);
$("#uc").val(/tkip/.test(c)&&/aes/.test(c)?"both":/tkip/.test(c)?"tkip":"aes");
sc();$("#up").focus();M("i","<b>"+e(a.ssid)+"</b>"+L(" selected."," seçildi."));
}
function ge(x){var m=((x&&x.responseText)||"").match(R);return m?$.trim(m[1]):"";}
function conn(){
var wi=$("#ub").val(),idx=+wi,oth=1-idx,ssid=$.trim($("#us").val()),sm=$("#um").val(),cp=$("#uc").val(),pw=$("#up").val();
if(!ssid)return M("e",L("SSID is empty.","SSID boş."));
if(sm!="0"&&(pw.length<8||pw.length>63))return M("e",L("Password must be 8-63 chars.","Şifre 8-63 karakter."));
$("#bc").prop("disabled",1);M("i",L("1/3: Preparing...","1/3: Hazırlanıyor..."));
P("formWlanSetup",{wlan_idx:oth,band:bv(oth),repeaterEnabled:""},function(){
M("i",L("2/3: Saving security...","2/3: Şifre kaydediliyor..."));
var ed={wlan_idx:wi,wpaSSID:5,security_method:sm};
if(sm!="0"){
ed.wpaAuth="psk";ed.pskFormat=0;ed.pskValue=pw;ed.dotIEEE80211W=0;ed.sha256=0;
if(sm==2||sm==6){if(cp!="aes")ed.ciphersuite_t=1;if(cp!="tkip")ed.ciphersuite_a=1;}
if(sm==4||sm==6){if(cp!="aes")ed.wpa2ciphersuite_t=1;if(cp!="tkip")ed.wpa2ciphersuite_a=1;}
}
P("formWlEncrypt",ed,function(x){
var er=ge(x);if(er){$("#bc").prop("disabled",0);return M("e",L("Error: ","Hata: ")+e(er));}
M("i",L("3/3: Connecting...","3/3: Bağlanıyor..."));
var sd={wlan_idx:wi,band:bv(idx),repeaterEnabled:"ON",repeaterSSID:ssid};
if($("#ac").is(":checked"))sd.chan=0;
P("formWlanSetup",sd,function(x2){
var er2=ge(x2);if(er2){$("#bc").prop("disabled",0);return M("e",L("Error: ","Hata: ")+e(er2));}
P("formDhcpMode",{dhcpMode:0,save:"Apply Changes"},function(){
M("o",L("Saved! Connecting in 10s...","Kaydedildi! 10 sn..."));setTimeout(function(){location.reload(1);},10000);
});});});});
}
function off(i){
if(!confirm(L("Disable repeater and restore standard DHCP?","Repeater kapatılıp normal DHCP açılsın mı?")))return;
M("i",L("Disabling...","Kapatılıyor..."));
P("formWlanSetup",{wlan_idx:i,band:bv(i),repeaterEnabled:""},function(){
P("formDhcpMode",{dhcpMode:2,save:"Apply Changes"},function(){
M("o",L("Disabled.","Kapatıldı."));setTimeout(function(){location.reload(1);},4000);
});});
}
$(function(){draw();sc();});
</script></body></html>