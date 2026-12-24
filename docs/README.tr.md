# haze-privacy-hook

[English](../README.md)

İçinde kişisel veri olan commit'i durduran git hook'ları: adınız, bir müşteriniz, adresiniz, bir kimlik numarası.

Sır tarayıcıları şifre ve anahtar arar. Test dosyasındaki bir adın müşteriniz olduğunu bilemezler. Siz bilirsiniz: bu
değerleri bilgisayarınızda kalan bir listeye yazarsınız, hook'lar her commit'i bu listeyle karşılaştırır.

![Terminal: içinde Voldemort adı geçen commit duruyor, ad değiştirilince geçiyor](images/stopped-commit.png)

Yalnızca `sh` ve `awk` ile yazıldı: git dışında bir şey kurmanız gerekmez, internete bağlanmaz. macOS, Linux ve
Windows'ta (Git for Windows) çalışır.

## Hızlı başlangıç

```sh
git clone https://github.com/yarimbyte/haze-privacy-hook.git ~/haze-privacy-hook
mkdir -p ~/.config/haze-privacy-hook
echo "Voldemort" >> ~/.config/haze-privacy-hook/denylist.txt
cd repo-klasorunuz
sh ~/haze-privacy-hook/install.sh
```

Ayarlar, güncelleme, kaldırma ve Husky ile kullanım: [kurulum rehberi](INSTALL.tr.md).

## Yasak listesi örnekleri

Her satıra bir değer, `~/.config/haze-privacy-hook/denylist.txt` dosyasında:

```text
# Kişiler
Voldemort
Tom Riddle

# Bir müşteri ve alan adı
Borgin and Burkes
borgin.example

# Kimsenin duymaması gereken bir proje
project-horcrux

# Adres ve telefon, genelde yazdığınız biçimde
13B Knockturn Alley
+44 20 7946 0958
```

Bu listeyle:

| Commit'te geçen | Sonuç |
|---|---|
| `VOLDEMORT`, `Voldemort'un` | Durur: büyük küçük harf ve kesme işaretinden sonraki ek fark etmez |
| `tom@borgin.example` | Durur: alan adı listede |
| `Voldemortun`, `TomRiddle` | Geçer: aynı tam kelime değil |
| `+442079460958` | Geçer: farklı yazılmış, kullandığınız her biçimi ekleyin |

Günlük kelimeleri eklemeyin: adı "Elma" olan bir müşteri, elmadan söz eden her satırı durdurur.

## Neye bakar

Commit'in eklediği satırlara, yeni ve adı değişen dosyaların adlarına, commit mesajına ve ikili dosyaların içindeki
metne bakar.

| Bulgu | Sonuç |
|---|---|
| Yasak listenizdeki bir değer, tam kelime olarak | Durdurur |
| Satırda numaranın türü de geçiyorsa, kontrol haneleri tutan VKN ya da TCKN | Durdurur |
| Tailscale makine adı (`*.ts.net`) | Durdurur |
| Özel ağ ya da Tailscale IPv4 adresi | Uyarır |
| Gerçek bir cihazın MAC adresi | Uyarır |
| `example.com` gibi örnek alan adları dışındaki e-posta adresi | Uyarır |
| İkili dosya | Uyarır; içinde yalnızca commit'i durduran değerler aranır |

- Büyük küçük harf fark etmez, Türkçe harfler sade halleriyle eşleşir: `ÇINAR` ile `cinar` aynıdır.
- Bulunan değer maskelenir, tamamı terminale ya da loga düşmez.
- Merge'de dosyalardaki bulgular yalnızca uyarıdır: o satırlara kendi commit'lerinde bakılmıştır.
- Bir satıra izin vermek için o satıra `privacy-allow` yazın.

## Ne yapmaz

Hataya karşı bir güvenlik ağıdır, engel değildir. `git commit --no-verify` taramayı atlar, kurulumdan önceki commit'lere
bakılmaz, `git rebase` ve `git cherry-pick` taranmamış satır getirebilir. Şifre ve anahtar aramaz, yanında bir sır
tarayıcısı kullanın. Tam liste [SECURITY.md](../SECURITY.md) dosyasındadır (İngilizce).

## Belgeler

| | Türkçe | English |
|---|---|---|
| Tanıtım | [docs/README.tr.md](README.tr.md) | [README.md](../README.md) |
| Kurulum | [docs/INSTALL.tr.md](INSTALL.tr.md) | [docs/INSTALL.md](INSTALL.md) |

[CONTRIBUTING.md](../CONTRIBUTING.md), [SECURITY.md](../SECURITY.md) ve [CHANGELOG.md](../CHANGELOG.md) İngilizcedir.

## Lisans

[Apache License 2.0](../LICENSE)

Diğer projeler ve videolar: [yarimbyte](https://github.com/yarimbyte) · [YouTube](https://www.youtube.com/@yarimbyte) · [Instagram](https://www.instagram.com/yarimbyte)
