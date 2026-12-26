# Ajan OS · Deney 1: geri alma

Soru: ajan sistemi bozarsa tek komutla, projeler kaybolmadan geri dönülür mü?

1. Proxmox paneli → local → ISO Images → Download from URL:
   `https://releases.ubuntu.com/26.04/ubuntu-26.04.1-live-server-amd64.iso` (SHA256'yı aynı sayfadaki `SHA256SUMS` ile karşılaştır)
2. Bu klasörü Proxmox sunucusuna kopyala, orada root ile: `bash kur.sh anahtar.pub`
3. Kurulum bitince ekrana yazılan komutları çalıştır, `ssh ajan@VM_ADRESI` ile bağlan.
4. `sudo deney boz --evet` → VM yeniden başlar → `sudo deney kontrol`

Günlük kullanım: `sudo geri kaydet AD`, `sudo geri liste`, `sudo geri don AD` (sonra yeniden başlat).

Sınırlar:
- `/home` geri alınmaz; projeler bilerek orada kalır.
- Ajan root olduğu için kayıtları da silebilir. Gerçek işte ayrıca Proxmox snapshot'ı al.
- VM hiç açılmazsa Ubuntu ISO'sundan `geri --ust` ile dönülür (komut `tohum/geri` başında).
- Yalnız SeaBIOS (Proxmox varsayılanı). Claude Code ve Codex bu deneyde kurulmaz.

# Adım 2: ajanlar ve otomatik kayıt

VM'nin içinde, `ajan` kullanıcısıyla: `bash ~/csyos/ajan/ajan-kur.sh`

- Claude Code, Codex ve temel geliştirme araçlarını kurar.
- Claude Code ya da Codex'e yazılan her istekten önce sistemin kaydı alınır (en sık 10 saniyede bir, en yeni 20 tanesi kalır). Elle alınan kayıtlar silinmez.
- Kayıt alınamazsa ajan yine çalışır, hata gösterilir.
- `geri don` sonrası kalan `@bozuk-...` sistemler kendiliğinden silinmez, yer kaplar.
- VM bulunduğu ağdan ayrılmaz; aynı ağdaki cihazlara ulaşabilir.

# Adım 3: `geri son` ve süreç sınırı

Kurulu VM'de: `bash ~/csyos/ajan/guncelle.sh` (sonunda kendini sınar)

- `sudo geri son` son istekten önceki hale hazırlar, ardından `sudo reboot`. `sudo geri liste` her kaydın yanında isteğin ilk 80 karakterini gösterir; bu metin yalnız root'a açıktır.
- `claude` ve `codex` kendiliğinden sınırlı çalışır: oturum başına bir çekirdek ve RAM'in yarısı (`/etc/ajan-os.conf`), bütün ajanlara toplam çekirdeklerin yarısı ve RAM'in %80'i.
- Ajan kapanınca arkada bıraktığı süreçler kapanır. Açık kalacak iş: `ajan acik AD -- KOMUT`.
- `ajan durum`, `ajan durdur AD`, `ajan gunluk AD`.
- Docker konteynerleri bu sınırın dışındadır.

# Adım 4: karşılaştırma

VM'nin içinde: `python3 ~/csyos/olcum/olc.py calistir --sistem ajan-os` (diğerleri: `duz-ubuntu`, `t3os`)
Sonuçları yan yana koymak için: `python3 olc.py karsilastir sonuc-*.json`

- Claude Code 10 görevi komutları sormadan yapar; yalnız deneme VM'sinde çalıştır. Kullanım hakkından yer.
- Üç VM'de RAM, çekirdek, model ve Claude Code sürümü aynı olmalı; değilse tablo uyarır.
- CPU, görev süresince bütün makinenin harcadığı işlemci saniyesidir.
- Geri alma bu 10 görevde ölçülmez, çünkü yeniden başlatma ister; `deney` ile ayrıca bakılır.
- Tek tur kesin sonuç değildir: aynı ajan her seferinde farklı davranabilir. Yayınlamadan önce en az 3 tur.
- Görevleri biz yazdık; sonuç yayınlanırsa görevler de yayınlanmalı.
- Düz Ubuntu VM'si: `DUZ=1 RAM=8192 DISK=64 bash kur.sh anahtar.pub`
