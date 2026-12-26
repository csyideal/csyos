# Bu makine ajanlar içindir

- Ubuntu Server üzerinde parolasız `sudo` yetkin var. Eksik aracı `apt-get install -y` ile kur.
- Projeler `/home/ajan` altında durur. Sistem geri alınınca `/home` değişmez.
- Her istekten önce sistemin kaydı kendiliğinden alınır. Riskli bir işten önce ayrıca `sudo geri kaydet AD` çalıştır.
- `sudo geri liste` kayıtları gösterir. `sudo geri don AD` ve ardından yeniden başlatma sistemi geri alır; bunu kullanıcıya sormadan yapma.
- Kullanıcı istemeden kayıt silme (`geri sil`).
- Geri alma yalnız bu makineyi kapsar: gönderilen mesaj, push ya da uzak sunucudaki değişiklik geri gelmez.
- Oturumun CPU ve RAM sınırı vardır. Oturum kapanınca arkada bıraktığın süreçler de kapanır.
- Açık kalması gereken işi (geliştirme sunucusu gibi) `nohup` ya da `&` ile değil `ajan acik AD -- KOMUT` ile başlat. `ajan durum`, `ajan gunluk AD` ve `ajan durdur AD` ile yönet.
- Tarayıcı kurulu: `google-chrome`. Ekran yok; `--headless` ile kullan (`--screenshot=DOSYA --window-size=EN,BOY`).
