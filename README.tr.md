# Tenda V12 AC1200 — Otomatik Universal Repeater Modu

![Donanım](https://img.shields.io/badge/Donan%C4%B1m-Tenda%20V12%20V1.0%20(AC1200)-ff7d00)
![Baz Yazılım](https://img.shields.io/badge/Baz%20Yaz%C4%B1l%C4%B1m-V56.1.1.12-blue)
![Dil Desteği](https://img.shields.io/badge/Aray%C3%BCz-T%C3%BCrk%C3%A7e%20%7C%20English-28a745)
![Lisans](https://img.shields.io/badge/Lisans-MIT-lightgrey)

**[English README](README.md)** | **Türkçe Rehber** | **[Teknik Mimari (docs/ARCHITECTURE.md)](docs/ARCHITECTURE.md)**

**Tenda V12 AC1200 (`V1.0`)** modem/router'da stok yazılımın gizlediği **WDS'siz gerçek Universal Repeater (Kablosuz İstemci + Yerel Wi-Fi AP + 4 Port Gigabit Ethernet Köprüsü)** özelliğini ve **%100 otomatik tak-çalıştır IP/DHCP** sistemini açar — Linux çekirdeğine (kernel) hiç dokunmadan ve modem arayüzünden güncelleme uyumluluğunu bozmadan.

---

## Bu Mod Neden Yapıldı?

Tenda V12 AC1200 (`V56.1.1.12`) stok arayüzünde yalnızca eski **WDS Tekrarlama (Wireless Repeating)** modu açıktır. Güncel fiber/ISP modemlerin (Turkcell Superonline, Türk Telekom, Vodafone Wi-Fi 6/7 ONT'leri, Mesh sistemler, telefon hotspot'ları) neredeyse hiçbiri WDS desteklemediği için Tenda V12 bunlara kablosuz bağlanamaz.

Oysa cihazdaki Realtek `RTL8685SB` + `RTL8192F` (2.4 GHz) + `RTL8812F` (5 GHz) yazılımı hem çekirdek hem de `boa` web sunucusu içinde **tam teşekküllü Universal Repeater (`wlan0-vxd` ve `wlan1-vxd`, NAT25 destekli)** motorunu zaten barındırıyor; yalnızca arayüzden gizlenmiş.

Bu proje o gizli motoru tertemiz açar ve arka plana hafif bir otomasyon servisi ekler: **2.4 GHz veya 5 GHz ağını seç, şifreyi gir — sonrasında Tenda'ya Ethernet'ten veya Wi-Fi'dan bağlanan her cihaz hiçbir manuel IP/DNS ayarı yapmadan klasik modem gibi internete çıkar.**

---

## Öne Çıkan Özellikler

- **WDS'siz Universal Repeater (5 GHz & 2.4 GHz):** Herhangi bir üst Wi-Fi modeme standart WPA/WPA2-PSK istemcisi gibi bağlanır; aynı anda Tenda'nın kendi 2.4 GHz / 5 GHz Wi-Fi yayınını ve 4 adet Gigabit LAN portunu tek ağda köprüler.
- **%100 Otomatik IP, Ağ Geçidi ve DHCP (`repeater_auto.sh`):**
  - Bağlanırken diğer bandın repeater'ını otomatik kapatır (L2 ağ döngüsü oluşmaz).
  - Üst modemin alt ağını, ağ geçidini (`192.168.1.1`, `192.168.0.1`, `10.0.0.1` fark etmeksizin) ve DNS adresini `udhcpc` ile otomatik keşfeder (DHCP cevap vermezse otomatik ICMP ping yedeği devreye girer).
  - **Otomatik IP Çakışma Çözümü:** Üst modem de `192.168.1.1` ise Tenda kendi arayüz IP'sini otomatik **`192.168.1.250`** yapar ve kalıcı olarak kaydeder.
  - Üst Wi-Fi arayüzünde (`wlan0-vxd` / `wlan1-vxd`) yalnızca DHCP (UDP 67/68) trafiğini `ebtables` ile izole eder (üst ağa asla DHCP sızmaz!) ve yerel izole `dnsmasq --port=0` DHCP havuzu (`.201–.248`) açar. Tüm Ethernet ve Wi-Fi cihazlarına **doğrudan üst modemin Gateway adresini** dağıtarak ISP ONT'lerinin NAT25 DHCP düşürme sorununu **çift NAT yapmadan** tam köprü hızında çözer.
  - **Kilitlenme Koruması:** Yanlış Wi-Fi şifresi girilirse veya üst modem kapanırsa ~12 sn sonra geçici yerel DHCP açar; Tenda arayüzüne erişiminiz asla kesilmez.
  - **Temiz Geri Dönüş:** **Kapat** dendiğinde repeater kapanır, `ebtables` kuralları temizlenir ve klasik modem DHCP'si otomatik geri açılır.
- **Ayrı Sol Menü Sekmesi (`Mod Araçları` / `Mod Tools`):** Sol menüde **İstatistik** altına temiz bir sekme ekler; altında **Universal Repeater** ve **Telnet** bulunur.
- **Çift Dilli Arayüz (Türkçe & İngilizce):** Tenda'nın sağ üstteki dil seçicisine göre anında **Türkçe ↔ English** döner.
- **Kayıpsız & Birebir Boyutta Paketleme (`delta = 0 bayt`):** Stok LZMA kernel dosyasına tek bayt dokunulmaz, kernel birebir orijinal flash ofsetinde (`0x3ed040`) kalır, tüm UNIX izinleri/UID/GID/symlink/`/dev` düğümleri korunur ve Realtek `cfg_check_image2 == 0x0000` kontrolü doğrulanır.

---

## Gerçek Donanım Hız ve Ping Testi

**Tenda V12 AC1200 (`V1.0` / Kart `V1.1`)** cihazında Gigabit fiber modeme kablosuz bağlıyken ölçülen gerçek değerler:

| Bağlantı Türü | Üst Modem Hattı | Ölçülen Hız | Üst Modem Pingi | Açıklama |
| --- | --- | --- | --- | --- |
| **Gigabit Ethernet (PC)** | 5 GHz (`wlan0-vxd`) | **~627 Mbps** | **2–3 ms** | 866 Mbps AC1200 fiziksel tavanının ~%97'si |
| **Tenda 5 GHz Wi-Fi (Tel)** | 5 GHz (`wlan0-vxd`) | **~200–280 Mbps** | **4–6 ms** | Tek 5 GHz radyo yarı-dupleks paylaşımı |
| **Gigabit Ethernet (PC)** | 2.4 GHz (`wlan1-vxd`) | **~70 Mbps** | **3–4 ms** | Standart 2.4 GHz 2x2 gerçek tavanı |

---

## Depodaki Dosyalar ve Görevleri

```text
tenda-v12-universal-repeater/
├── patch_firmware.py              # Stok .bin dosyasını yamalayan ve doğrulayan CLI aracı
├── mod_files/
│   ├── universalRepeater.asp      # Çift dilli (TR/EN) Universal Repeater web arayüzü
│   └── repeater_auto.sh           # Otomatik köprü, IP çakışma önleyici, ebtables & DHCP servisi
├── docs/
│   └── ARCHITECTURE.md            # Realtek firmware formatı, NAT25 & ebtables teknik mimarisi
├── README.md                      # İngilizce ana dokümantasyon
├── README.tr.md                   # Türkçe tam rehber (bu dosya)
├── LICENSE                        # MIT Lisansı
└── .gitignore                     # .bin ve geçici derleme dosyalarını Git dışında tutar
```

### Modem Yazılımı İçinde Değişen Dosyalar (`sqfsdiff` ile doğrulanmıştır)

Linux çekirdeğine ve stok ikili dosyalara (`boa`, `libmib.so`, `configd` vb.) **hiç dokunulmaz**; SquashFS kök dosya sisteminde yalnızca 7 dosya eklenir/güncellenir:

| Modem İçi Yol | İşlem | Görev |
| --- | --- | --- |
| `/home/httpd/web/universalRepeater.asp` | Eklendi (`0775`) | Çift dilli ağ tarayıcı, canlı durum tablosu, otomatik DHCP bilgi çubuğu ve tek tık bağlantı |
| `/home/httpd/web/rp_state.txt` | Symlink (`0777`) | `/var/run/rp_auto.state` dosyasını arayüze canlı durum olarak sunar |
| `/home/httpd/web/index.html` | Güncellendi | **İstatistik** altına **Mod Tools / Mod Araçları** sekmesini (`Universal Repeater` + `Telnet`) ekler |
| `/home/httpd/web/lang/tr/lang.json` | Güncellendi | `"Mod Tools": "Mod Araçları"` çevirisini ekler |
| `/etc/scripts/repeater_auto.sh` | Eklendi (`0755`) | `/proc/wlan*-vxd/sta_info` izler, üst modemi bulur, `ebtables` + `dnsmasq --port=0` yönetir |
| `/etc/rc` | Güncellendi | Açılışta `/etc/scripts/repeater_auto.sh` servisini arka planda başlatır |
| `/etc/buildsfversion` | Güncellendi | Sürüm etiketini `V56.1.1.12-Mod4` yapar |

---

## Uyumluluk ve Güvenlik Uyarıları

- **Desteklenen Model:** Tenda V12 AC1200 (**Donanım Revizyonu `V1.0`**)
- **Baz Stok Yazılım:** `US_V12V1.0re_V56.1.1.12_multi_TDE01.bin`

> **Önemli Uyarılar:**
> 1. Farklı model veya donanım revizyonlarına (`V2.0` vb.) **kesinlikle yüklemeyin**.
> 2. Yüklemeyi her zaman Tenda web arayüzünden (**Sistem Ayarları → Firmware Yükseltme**) yapın. Web yükseltme `.bin` dosyasını **asla** CH341A gibi harici SPI programlayıcıyla doğrudan flash çipine yazmayın.
> 3. Tüm firmware işlemlerinin sorumluluğu kullanıcıya aittir.

---

## İndirme (Hazır `.bin`) veya Kendin Derleme

### Seçenek A — Hazır `.bin` İndir (En Kolay Yol)

Canlı donanımda test edilmiş çift dilli (TR/EN) hazır firmware'i doğrudan **[GitHub Releases (v4.0)](https://github.com/HolyZephyros/tenda-v12-universal-repeater/releases/latest)** bölümünden indirebilirsiniz:

- **Dosya:** `Tenda_V12_V1.0_V56.1.1.12_UniversalRepeater_Mod_v4.bin` (`7,165,773` bayt)
- **SHA256:** `9f32e29df70dd16f979cfc296093a930b9d294c6846b810db077112253b77d79`

İndirdikten sonra doğrudan **[Yükleme ve Kurulum](#yükleme-ve-kurulum)** adımına geçebilirsiniz.

### Seçenek B — Stok ROM'dan Kendin Üret (`patch_firmware.py`)

### 1. Gereksinimler

- **Python 3.8+** *(ek kütüphane gerektirmez, sadece standart kütüphane kullanır)*
- **`squashfs-tools-ng`** (`sqfs2tar`, `tar2sqfs`, isteğe bağlı `sqfsdiff`):
  - **Linux (Ubuntu/Debian):** `sudo apt install squashfs-tools-ng`
  - **Windows:** [AgentD/squashfs-tools-ng Releases](https://github.com/AgentD/squashfs-tools-ng/releases) sayfasından `squashfs-tools-ng-*-mingw64.zip` indirip içindeki `bin/` klasörünü bir yere çıkarın (ör. `C:\tools\squashfs-tools-ng\bin`).

### 2. Stok `.bin` Dosyasını Yamalama

```bash
git clone https://github.com/HolyZephyros/tenda-v12-universal-repeater.git
cd tenda-v12-universal-repeater
```

Resmi `US_V12V1.0re_V56.1.1.12_multi_TDE01.bin` dosyasını bu klasöre koyup çalıştırın:

- **Windows (PowerShell / CMD):**
  ```powershell
  python patch_firmware.py US_V12V1.0re_V56.1.1.12_multi_TDE01.bin --sqtools C:\tools\squashfs-tools-ng\bin -o Tenda_V12_UniversalRepeater_Mod.bin
  ```
- **Linux / macOS:**
  ```bash
  python3 patch_firmware.py US_V12V1.0re_V56.1.1.12_multi_TDE01.bin -o Tenda_V12_UniversalRepeater_Mod.bin
  ```

Çıktıda mutlaka şu satırların geçtiğini doğrulayın:
```text
  Size:        7165773 bytes (delta=+0B)
  Kernel offs: 0x3ed040 (stock: 0x3ed040)
  Checksum:    0x432b -> cfg_check_image2=0x0000 (PASS)
=== PATCH & VERIFICATION PASSED! ===
```

---

## Yükleme ve Kurulum

1. Tenda arayüzüne girin (`http://192.168.1.1`) → **Sistem Ayarları → Firmware Yükseltme** → ürettiğiniz `Tenda_V12_UniversalRepeater_Mod.bin` dosyasını yükleyin.
2. Modem güncellenip yeniden başlayana kadar **~90 saniye** bekleyin (elektriği kesmeyin!), ardından sayfayı `Ctrl+F5` ile yenileyin.
3. Sol menüde **İstatistik** altında yeni **`Mod Araçları`** sekmesine tıklayın → **Universal Repeater** sayfasını açın.
4. **Wi-Fi Tara** butonuna basın → bağlanmak istediğiniz **5 GHz** *(yüksek hız için önerilir)* veya **2.4 GHz** ağına **Seç** deyin.
5. Şifreyi girip **Kaydet ve Bağlan**'a tıklayın ve ~10–15 saniye bekleyin:
   - Üst modeminiz `192.168.1.1` ise Tenda kendi arayüz IP'sini otomatik **`http://192.168.1.250`** yapar.
   - Tenda'ya **Ethernet** veya **Wi-Fi** ile bağlanan tüm cihazlar otomatik `.201–.248` IP'si, doğrudan üst modem Gateway'i ve DNS'i alarak internete çıkar!

---

## Sık Sorulan Sorular

<details>
<summary><b>Ethernet'te ~627 Mbps alırken Tenda 5 GHz Wi-Fi'da telefonda neden ~200–280 Mbps alıyorum?</b></summary>

Tenda V12 içinde tek bir 5 GHz radyo çipi (`RTL8812F`) bulunur. Ethernet'te 5 GHz radyo zamanının %100'ünü üst modeme ayırır. Telefon Tenda'nın 5 GHz Wi-Fi'sına bağlandığında ise aynı radyo aynı kanalda hem veriyi alıp hem telefona geri yayınlamak zorunda kalır (*half-duplex*). Bu donanımsal sınırdır; ping ise 2 katına çıkmaz, yalnızca +2–4 ms eklenir.
</details>

<details>
<summary><b>Üst modemin şifresini yanlış girersem veya üst modem kapanırsa arayüze girebilir miyim?</b></summary>

Evet. Üst bağlantı 12 saniye boyunca kurulamazsa `repeater_auto.sh` geçici yerel DHCP (`2m` kira) başlatır; böylece `http://192.168.1.250` (veya `192.168.1.1`) arayüzüne girip şifreyi her zaman düzeltebilirsiniz.
</details>

<details>
<summary><b>Normal klasik modem/router moduna veya orijinal yazılıma nasıl dönerim?</b></summary>

- **Repeater'ı kapatmak için:** **Mod Araçları → Universal Repeater** sayfasında **Kapat** butonuna basın; Tenda'nın klasik DHCP sunucusu otomatik geri açılır.
- **Orijinal yazılıma dönmek için:** Resmi `US_V12V1.0re_V56.1.1.12_multi_TDE01.bin` dosyasını **Sistem Ayarları → Firmware Yükseltme** ekranından tekrar yüklemeniz yeterlidir.
</details>

---

## Lisans

[MIT Lisansı](LICENSE) altında paylaşılmıştır. Tenda®, Shenzhen Tenda Technology Co., Ltd.'nin tescilli markasıdır; yükleme sorumluluğu kullanıcıya aittir.
