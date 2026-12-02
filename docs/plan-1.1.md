# 1.1 planı: kullanıcıdan kelime önerisi

Karar (2 Aralık 2026): kullanıcılar yeni bahis sitesi / dolandırıcılık kelimesi önerebilsin. **Telefon numarası alınmaz.**

## Uygulamada
- Kurallarım › "Hep durdur"a kelime eklerken: ☐ "Bunu herkes için öner" (isteğe bağlı, varsayılan kapalı).
- Ayrıca "Yeni bir bahis sitesi mi gördün?" kutusu: site adı ya da kelime yazılır.
- Gönderilen: yalnızca kelime (+ uygulama sürümü). Mesaj metni, numara, gönderici gönderilmez.
- Numara gibi görünen girdiler (rakamların çoğunluğu) öneriye gönderilmez; sadece kullanıcının kendi listesine eklenir.

## Sunucu
- `server/` (Cloudflare Worker, ücretsiz katman). Kayıt: kelime, sayaç, ilk/son görülme. Kimlik yok; kötüye kullanıma karşı istek sınırı.
- Doğrudan listeye girmez: birkaç farklı öneriyi geçen kelimeler aday olur, test edilir, geliştirici onayıyla `rules.json`'a eklenir.

## Değişecekler
- Gizlilik metni (TR/EN): isteğe bağlı kelime önerisi.
- App Privacy: User Content › Other User Content, Not Linked to You, tracking yok, amaç App Functionality.
- Geliştiricinin Cloudflare hesabı açması gerekiyor.
