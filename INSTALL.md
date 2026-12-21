# Installation

[Türkçe](#kurulum)

You need `git` and nothing else. On Windows run the commands in **Git Bash**, which comes with
[Git for Windows](https://gitforwindows.org).

## 1. Get the package

Once per computer:

```sh
git clone https://github.com/yarimbyte/haze-privacy-hook.git ~/haze-privacy-hook
```

## 2. Write your denylist

One value per line: your name, address, a customer, a project nobody should see. It stays on your computer; never
put it in a repository. Save it as UTF-8.

```sh
mkdir -p ~/.config/haze-privacy-hook
echo "Voldemort" >> ~/.config/haze-privacy-hook/denylist.txt
```

Upper and lower case do not matter, Turkish letters match their plain forms (`ÇINAR` and `cinar`), only whole words
count, and lines starting with `#` are comments. Values under 3 characters are ignored. Without this file only the
general rules run.

## 3. Turn it on in a repository

Once per repository, from inside it:

```sh
cd path/to/your-repository
sh ~/haze-privacy-hook/install.sh
```

A hook you already have is kept and runs after the scan.

## 4. Try it

```sh
echo "Voldemort was here" > privacy-test.txt
git add privacy-test.txt
git commit -m "Try the scan"
```

The commit stops and names the file and line, with the value masked:

```text
privacy: STOP privacy-test.txt:1: denylist line 1: v*** (9 chars)
```

Clean up:

```sh
git rm -f privacy-test.txt
```

## Settings

Add `--global` to apply a setting to every repository.

```sh
git config privacyhook.denylist ~/my-list.txt            # another place for the denylist
git config privacyhook.testNetwork 192.0.2.0/24          # an address range that never warns
```

To let one line through, write `privacy-allow` in it.

## Update

```sh
git -C ~/haze-privacy-hook pull
```

Then run `sh ~/haze-privacy-hook/install.sh` again in each repository: every repository has its own copy.

## Remove

From inside the repository. Your earlier hooks come back:

```sh
sh ~/haze-privacy-hook/install.sh --uninstall
```

## Husky, or your own hook folder

When `core.hooksPath` points outside the repository's git directory, the installer changes nothing and prints the lines
to add yourself. With Husky, put this at the top of `.husky/pre-commit`, `.husky/pre-merge-commit` and
`.husky/commit-msg`, each with its own hook name:

```sh
sh ~/haze-privacy-hook/hooks/pre-commit "$@" || exit 1
```

These lines work only on computers that have the package in that folder.

---

# Kurulum

Yalnızca `git` gerekir. Windows'ta komutları, [Git for Windows](https://gitforwindows.org) ile gelen **Git Bash**
içinde çalıştırın.

## 1. Paketi indirin

Bilgisayar başına bir kez:

```sh
git clone https://github.com/yarimbyte/haze-privacy-hook.git ~/haze-privacy-hook
```

## 2. Yasak listenizi yazın

Her satıra bir değer: adınız, adresiniz, bir müşteri, kimsenin görmemesi gereken bir proje. Dosya bilgisayarınızda
kalır, hiçbir repoya koymayın. UTF-8 olarak kaydedin.

```sh
mkdir -p ~/.config/haze-privacy-hook
echo "Voldemort" >> ~/.config/haze-privacy-hook/denylist.txt
```

Büyük küçük harf fark etmez, Türkçe harfler sade halleriyle eşleşir (`ÇINAR` ile `cinar`), yalnızca tam kelime
aranır, `#` ile başlayan satırlar açıklamadır. 3 karakterden kısa değerler atlanır. Bu dosya yoksa yalnızca genel
kurallar çalışır.

## 3. Bir repoda açın

Repo başına bir kez, reponun içinden:

```sh
cd repo-klasorunuz
sh ~/haze-privacy-hook/install.sh
```

Zaten bir hook'unuz varsa silinmez, taramadan sonra çalışır.

## 4. Deneyin

```sh
echo "Voldemort was here" > privacy-test.txt
git add privacy-test.txt
git commit -m "Try the scan"
```

Commit durur, dosyayı ve satırı söyler, değeri maskeler:

```text
privacy: STOP privacy-test.txt:1: denylist line 1: v*** (9 chars)
```

Temizleyin:

```sh
git rm -f privacy-test.txt
```

## Ayarlar

Bir ayarı bütün repolarda geçerli kılmak için `--global` ekleyin.

```sh
git config privacyhook.denylist ~/listem.txt             # yasak listesi başka yerdeyse
git config privacyhook.testNetwork 192.0.2.0/24          # hiç uyarı vermeyecek adres aralığı
```

Tek bir satıra izin vermek için o satıra `privacy-allow` yazın.

## Güncelleme

```sh
git -C ~/haze-privacy-hook pull
```

Sonra her repoda `sh ~/haze-privacy-hook/install.sh` komutunu yeniden çalıştırın: her reponun kendi kopyası vardır.

## Kaldırma

Reponun içinden. Eski hook'larınız geri gelir:

```sh
sh ~/haze-privacy-hook/install.sh --uninstall
```

## Husky ya da kendi hook klasörünüz

`core.hooksPath` reponun git klasörünün dışını gösteriyorsa kurucu hiçbir şeyi değiştirmez, eklemeniz gereken satırları
yazar. Husky'de `.husky/pre-commit`, `.husky/pre-merge-commit` ve `.husky/commit-msg` dosyalarının en üstüne, her
birine kendi hook adıyla şunu ekleyin:

```sh
sh ~/haze-privacy-hook/hooks/pre-commit "$@" || exit 1
```

Bu satırlar yalnızca paketin o klasörde bulunduğu bilgisayarlarda çalışır.
