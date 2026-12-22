# Online Retail Müşteri Analizi

[![Python](https://img.shields.io/badge/Python-3.11-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![pandas](https://img.shields.io/badge/pandas-150458?logo=pandas&logoColor=white)](https://pandas.pydata.org/)
[![Jupyter](https://img.shields.io/badge/Jupyter-F37626?logo=jupyter&logoColor=white)](https://jupyter.org/)
[![statsmodels](https://img.shields.io/badge/statsmodels-4051B5)](https://www.statsmodels.org/)
[![Power BI](https://img.shields.io/badge/Power%20BI-F2C811?logo=powerbi&logoColor=black)](https://www.microsoft.com/power-platform/products/power-bi)
[![Durum](https://img.shields.io/badge/durum-devam%20ediyor-orange)](#yol-haritası)
[![Veri: CC BY 4.0](https://img.shields.io/badge/veri-CC%20BY%204.0-lightgrey)](https://creativecommons.org/licenses/by/4.0/)

**Bir online hediyelik eşya perakendecisi satışlarını hangi yönde büyütmeli: hangi müşterilerde, hangi pazarlarda, hangi ürünlerde ve hangi dönemlerde?**

Bu projede İngiltere merkezli bir online perakendecinin bir yıllık işlem verisi kullanılarak bu iş sorusu yanıtlanmaktadır. Veri SQL (PostgreSQL) ile yüklenip temizlenmekte, analiz betimsel istatistiklerden başlayıp hipotez testleri, kohort analizi ve müşteri yaşam boyu değeri (CLV) modellemesiyle ilerlemekte, bir Power BI gösterge paneliyle (dashboard) tamamlanmaktadır.

> English version: [README.md](README.md)

**Durum:** Proje devam etmektedir. Analiz planı, ön betimsel inceleme ve SQL ile veri hazırlığı tamamlanmış; betimsel analiz, hipotez testleri ve modeller hazırlanmaktadır (bkz. [Yol haritası](#yol-haritası)).

---

## İçindekiler

- [İş sorusu](#is-sorusu)
- [Alt sorular](#alt-sorular)
- [Hipotezler](#hipotezler)
- [Veri](#veri)
- [Değişkenler](#değişkenler)
- [Değişkenler arası ilişkiler](#değişkenler-arası-ilişkiler)
- [Veri hazırlığı](#veri-hazırlığı)
- [Ön betimsel bulgular](#ön-betimsel-bulgular)
- [Yöntemler ve araçlar](#yöntemler-ve-araçlar)
- [Klasör yapısı](#klasör-yapısı)
- [Yeniden üretme](#yeniden-üretme)
- [Yol haritası](#yol-haritası)
- [Kısıtlar](#kısıtlar)
- [Veri kaynağı ve lisans](#veri-kaynağı-ve-lisans)

---

<a id="is-sorusu"></a>

## İş sorusu

Firma tüm müşterilerine aynı şekilde davranmaktadır. Satış kayıtları kullanılarak şu soru sorulmaktadır:

**Firma satışlarını hangi yönde büyütmelidir: hangi müşteri tipinde, hangi coğrafyada, hangi ürünlerde ve hangi dönemde?**

Veride maliyet ve kâr marjı bilgisi bulunmadığından kâr değil, **ciro** analiz edilmektedir. Veri tek bir firmaya ait olduğundan bulgular pazarın büyüklüğünü değil, firmanın kendi satışlarını yansıtmaktadır.

## Alt sorular

İş sorusu beş analitik alt soruya ayrılmıştır. Her soru bir ya da birden fazla hipoteze karşılık gelmektedir.

| Eksen | Alt soru | Hipotezler |
| --- | --- | --- |
| Müşteri tipi | Müşteri tabanı toptancı ve perakende olmak üzere iki ayrı pazardan mı oluşmaktadır; toptancılar daha fazla değer üretip daha uzun süre kalmakta mıdır? | H1, H2, H8 |
| Coğrafya | Yurt dışı müşteriler müşteri başına İngiltere müşterilerinden daha fazla ciro üretmekte midir? | H3 |
| Ürün | Ciro ürünler arasında ne kadar yoğunlaşmıştır, hangi fiyat dilimleri ciroyu sürüklemektedir ve uzun kuyruk ürünlerin rolü nedir? | H4, H5, H6 |
| Zaman | Özel gün ürünlerinin satışı ilgili günden ne kadar önce zirve yapmaktadır? | H7 |
| Müşteri değeri | Geçmişte en değerli olan müşteriler gelecekte de en değerli kalmakta mıdır ve hangi değerli müşteriler kayıp riski taşımaktadır? | H9 |

## Hipotezler

| Kod | Hipotez | Analiz birimi | Planlanan yöntem |
| --- | --- | --- | --- |
| H1 | Toptancı müşteriler perakende müşterilere göre müşteri başına daha yüksek ciro üretir ve firmayla daha uzun ilişki sürdürür. | Müşteri | log(Monetary), Frequency ve ilişki süresi için Welch t ya da Mann–Whitney U; etki büyüklüğü (Cohen d, r) |
| H2 | Aynı üründe sipariş miktarı arttıkça birim fiyat düşer (kademeli fiyat yapısı). | Satır, ürün içi | log(UnitPrice) ~ log(Quantity), dört adımlı sabit etkili regresyon (aşağıda) |
| H3 | Yurt dışı müşteriler müşteri başına İngiltere müşterilerinden daha yüksek ciro üretir. | Müşteri | Welch t ya da Mann–Whitney U; etki büyüklüğü |
| H4 | Ciro az sayıda üründe yoğunlaşmıştır (Pareto). | Ürün | Lorenz eğrisi, Gini katsayısı, ABC analizi |
| H5 | Yüksek fiyat dilimi, hacim düşüklüğüne rağmen gelirde baskındır. | Ürün | Fiyat dilimlerine göre ciro payı; Kruskal–Wallis ve Dunn post hoc |
| H6 | Uzun kuyruk ürünler ciroya az katkı sağlar ancak değerli müşteriler tarafından alınır. | Ürün ve müşteri | C sınıfının ciro payı; değerli müşteriler ile diğerleri için ki-kare ve Cramér'in V katsayısı |
| H7 | Özel gün ürünlerinin satışı ilgili günden belirli bir süre önce zirve yapar. | Ürün × hafta | Haftalık satış serisi; zirve haftası ile özel gün arasındaki gecikme |
| H8 | Toptancıların elde tutma oranı perakende müşterilerden yüksektir. | Müşteri | Müşteri tipine göre kohort elde tutma (retention) eğrileri; ikinci alıma kadar geçen süre için Kaplan–Meier ve log-rank testi |
| H9 | Geçmiş ciroya göre en değerli müşteriler ile beklenen gelecek değere (CLV) göre en değerli müşteriler tam örtüşmez; yüksek cirolu müşterilerin bir kısmı kayıp riski taşır. | Müşteri | BG/NBD ve Gamma–Gamma modelleri; Monetary ve CLV'ye göre ilk %20'nin örtüşmesi; yüksek cirolu müşterilerde aktif olma olasılığının dağılımı |

**H2'nin model adımları.** Fiyat, sipariş miktarına göre fiyat listesinden belirlendiğinden birim fiyat bağımlı değişken olarak alınmıştır. Miktar katsayısı dört model boyunca izlenecektir:

1. Model 1: log(UnitPrice) ~ log(Quantity) + ürün sabit etkisi
2. Model 2: + hafta sabit etkisi (tüm ürünleri etkileyen sezon dalgalanmaları)
3. Model 3: + özel gün penceresi göstergesi (özel gün ürünlerinde sezon öncesi fiyat ve sezon sonu indirimi)
4. Model 4: + müşteri sabit etkisi (miktara dayalı fiyatlandırmanın müşteriye özel fiyat listesinden ayrılması)

Katsayı Model 1'den Model 4'e belirgin biçimde değişmezse kademeli fiyat yapısı gerçek kabul edilecektir. Sonuç neden-sonuç ilişkisi olarak değil, fiyatlandırma yapısının bir tarifi olarak yorumlanacaktır.

**H8'in tasarımı.** Müşteriler ilk alım ayına göre kohortlara ayrılacaktır. İkinci alım yapmamış müşteriler sansürlü gözlem olarak ele alınacaktır.

**H9'un tasarımı.** Modeller 01.12.2010–31.08.2011 verisiyle kalibre edilecek, 01.09.2011–09.12.2011 dönemiyle test edilecektir. Test dönemi yılın en yoğun dönemine denk geldiğinden doğruluk mutlak hatayla değil, sıralama uyumuyla (Spearman korelasyonu) ölçülecektir. Gamma–Gamma modelinin varsayımı (işlem sıklığı ile ortalama sepet tutarı arasında korelasyon olmaması) önceden kontrol edilecektir. Recency ve müşteri yaşı için referans tarihi 10.12.2011'dir.

**Test seçimi.** Normal dağılım referans model olarak alınacak, verinin gerçekte uyduğu dağılımla karşılaştırılacaktır. Dağılım varsayımı karşılanmazsa parametrik olmayan test esas alınacaktır. Anlamlılık düzeyi α = 0,05 olup her testte etki büyüklüğü raporlanacaktır.

## Veri

| Özellik | Değer |
| --- | --- |
| Kaynak | [UCI Machine Learning Repository – Online Retail](https://archive.ics.uci.edu/dataset/352/online+retail) (Chen, 2015) |
| Firma | İngiltere'de kayıtlı, mağazası olmayan online perakendeci; ağırlıklı olarak her türlü özel gün için hediyelik eşya satmakta, müşterilerinin önemli bir kısmı toptancıdır |
| Dönem | 01.12.2010 – 09.12.2011 (Aralık 2011 kısmi) |
| Satır | 541.909 işlem satırı |
| Fatura | 25.900 |
| Kimliği bilinen müşteri | 4.372 |
| Ürün kodu | 4.070 |
| Ülke | 38 |

İki yıllık Online Retail II verisi de değerlendirilmiştir. Tüm hipotezler bir yıllık veriyle test edilebildiğinden mevsimsellik analizi kapsam dışında bırakılmıştır.

## Değişkenler

### Ham değişkenler

| Değişken | Açıklama | Ölçek türü | Not |
| --- | --- | --- | --- |
| InvoiceNo | Fatura numarası; bir fatura birden çok satırdan oluşur | Nominal (kimlik) | `C` önekli faturalar iptal, `A` önekli faturalar şüpheli alacak düzeltmesidir |
| StockCode | Ürün kodu | Nominal (kimlik) | Harf sonekli kodlar ürün varyantıdır ve ayrı ürün olarak tutulmaktadır |
| Description | Ürün adı (serbest metin) | Nominal (metin) | Özel gün ürünlerinin etiketlenmesinde kullanılmaktadır (H7) |
| Quantity | Satırdaki adet | Kesikli, oran ölçeği | Negatif değerler iade, iptal ya da stok düzeltmesidir |
| InvoiceDate | Fatura tarihi ve saati | Tarih-saat (aralık ölçeği) | Tarih farkları (gün) oran ölçeğindedir |
| UnitPrice | Birim fiyat (GBP) | Sürekli, oran ölçeği | Medyan £2,08 |
| CustomerID | Müşteri numarası | Nominal (kimlik) | Satırların yaklaşık %25'inde eksiktir |
| Country | Müşterinin ülkesi | Nominal | H3 için İngiltere/yurt dışı olarak ikiye indirgenmektedir |

### Türetilen değişkenler

| Değişken | Tanım | Düzey | Kullanım |
| --- | --- | --- | --- |
| Ciro | Quantity × UnitPrice (GBP) | Satır | Tüm ciro ölçüleri |
| İptal göstergesi | Fatura `C` ile başlıyorsa | Satır | Temizleme, iade oranı |
| Recency | Referans tarihi − son alım tarihi (gün) | Müşteri | Betimsel, H9 |
| Frequency | Benzersiz fatura sayısı | Müşteri | H1 |
| Monetary | Toplam net ciro (GBP) | Müşteri | H1, H3, H6, H9 |
| Ortalama sepet tutarı | Monetary/Frequency | Müşteri | H1 |
| İlişki süresi | Son alım − ilk alım (gün) | Müşteri | H1 |
| İade oranı | İade edilen tutar/brüt ciro | Müşteri | Betimsel |
| Toptancılık skoru | Satır başına medyan miktar | Müşteri | Müşteri tipi |
| Müşteri tipi | Toptancı/perakende (eşik Gauss karışım modeliyle belirlenecektir) | Müşteri | H1, H8 |
| Bölge | İngiltere/yurt dışı | Müşteri | H3 |
| Fiyat dilimi | Ürünün medyan birim fiyatına göre dilim | Ürün | H5 |
| ABC sınıfı | Kümülatif ciro payına göre A/B/C | Ürün | H4, H6 |
| Özel gün etiketi | Açıklamadaki anahtar kelimelerden (Noel, Paskalya, Sevgililer Günü, Cadılar Bayramı, Anneler Günü) | Ürün | H7 |
| Eksik kimlik göstergesi | CustomerID eksikse | Fatura | Eksiklik analizi |
| Kohort | İlk alım ayı | Müşteri | H8 |
| İkinci alıma kadar süre | İlk ve ikinci alım günleri arasındaki gün; ikinci alım yoksa referans tarihinde sansürlü | Müşteri | H8 |
| Müşteri yaşı (T) | Referans tarihi − ilk alım tarihi (gün) | Müşteri | H9 |
| Aktif olma olasılığı | BG/NBD modelinin çıktısı, P(alive) | Müşteri | H9 |
| CLV | BG/NBD ve Gamma–Gamma ile beklenen dönem cirosu (GBP) | Müşteri | H9 |

## Değişkenler arası ilişkiler

İlişkiler üç türe ayrılmıştır: **nedensel** (karıştırıcı ve ara değişken), **tanımsal** (bir değişkenin diğerlerinden hesaplanması) ve **seçim** (filtrelemenin kalan veriyi değiştirmesi). Türetilmiş bir değişken ile bileşenleri aynı modelin iki tarafına konulmayacaktır, çünkü bu tür bir model formülden gelen ilişkiyi bulgu gibi gösterir.

| Değişken | İlişki türü | Açıklama |
| --- | --- | --- |
| Özel gün dönemi | Karıştırıcı | Sezon öncesi stok nedeniyle sipariş miktarını, sezon fiyatı ve sezon sonu indirimi nedeniyle birim fiyatı etkiler |
| Müşteri tipi | Karıştırıcı; ara değişken yolu sınanmaktadır | Toptancılar hem çok alır hem ayrı bir fiyat listesinden alabilir; fiyat etkisinin miktar üzerinden geçip geçmediği H2'nin Model 4'üyle sınanmaktadır |
| Fatura tarihi | Karıştırıcının ölçüldüğü değişken | Özel gün penceresi ve hafta etkisi tarihten türetilmektedir |
| İptal | Seçim değişkeni (çarpıştırıcıya yakın) | Siparişten sonra oluşur; büyük siparişler ve hatalı fiyatlar daha sık iptal edilir. İptallerin dışlanması H2'yi etkileyebileceğinden sağlamlık kontrolü yapılacaktır |
| Ciro, Monetary, Frequency, iade oranı | Tanımsal | Miktar, fiyat ve faturalardan hesaplanmaktadır |
| Toptancılık skoru | Tanımsal | Satır başına medyan miktardır; bu nedenle H1'de miktardan bağımsız ölçüler (Frequency, ilişki süresi) de kullanılmaktadır |

## Veri hazırlığı

Veri hazırlığı `SQL/` klasöründeki **SQL (PostgreSQL 16)** script'leriyle yapılmıştır. Satırlar mümkün olduğunca silinmeyip işaretlenmekte, her analiz kendi filtresini kullanmaktadır.

| # | Durum | Karar |
| --- | --- | --- |
| 1 | Birebir tekrar eden satırlar (5.268) | Silinmekte, ilk kayıt tutulmaktadır |
| 2 | `A` önekli faturalar, şüpheli alacak düzeltmesi (3) | Silinmektedir |
| 3 | İptal faturaları (`C`) | Satışlardan çıkarılmakta, iade ve net ciro hesabında kullanılmaktadır |
| 4 | `C` dışındaki negatif miktarlar | Dışlanmaktadır (fiyatı sıfır olan stok düzeltmeleri) |
| 5 | Birim fiyat ≤ 0 | Dışlanmaktadır |
| 6 | Ürün dışı kodlar (posta, taşıma, ücretler, banka masrafı, manuel düzeltme, numune, hediye çeki) | Ciro ve ürün analizlerinden dışlanmaktadır |
| 7 | Eksik ürün açıklamaları | Aynı ürün kodunun açıklamasından doldurulmaktadır |
| 8 | Eksik CustomerID | Tutulup işaretlenmektedir: toplam, ülke ve ürün sonuçlarına dahil, müşteri düzeyindeki sonuçlardan hariçtir |
| 9 | Belirsiz ülke (Unspecified, European Community) | H3'ten dışlanmaktadır |
| 10 | Aynı müşterinin 24 saat içinde aynı ürün ve aynı miktarla iptal ettiği siparişler (80.995 ve 74.215 adetlik iki uç sipariş dahil) | Hatalı sipariş olarak dışlanmaktadır |
| 11 | Aralık 2011 (kısmi ay) | Tutulmakta, aylık karşılaştırmalarda belirtilmektedir |
| 12 | Harf sonekli ürün kodları | Ayrı ürün olarak tutulmaktadır |

### Analiz tabloları

SQL script'leri her analiz birimi için bir tablo kurmakta ve bu tabloları `Data/Processed/` klasörüne aktarmaktadır.

| SQL view'ı | Dışa aktarılan dosya | Bir satır | Kullanıldığı yer |
| --- | --- | --- | --- |
| `vw_lines_clean` | `Lines_Clean.csv` | gerçek bir satışın bir ürün kalemi | H2 |
| `vw_invoices` | `Invoices.csv` | bir satış faturası | Eksiklik analizi, H9 |
| `vw_customers` | `Customers.csv` | kimliği bilinen bir müşteri | H1, H3, H6, H8, H9 |
| `vw_products` | `Products.csv` | bir ürün kodu | H4, H5, H6 |
| `vw_product_weekly` | `Product_Weekly.csv` | bir ürünün bir haftası | H7 |

**Uç değerler** standart IQR kuralıyla tespit edilmektedir. Bir sonucu bozmaları hâlinde dönüşüm yerine winsorizasyon uygulanacaktır; bu işlem yalnızca ortalama karşılaştırmalarında (H1, H3) yapılacaktır. Yoğunlaşma ölçülerinde (H4, H6) uç değerin kendisi bulgu olduğundan ham ciro kullanılacaktır.

**Eksik CustomerID.** MICE dahil hiçbir imputasyon uygulanmamaktadır. Müşteri kimliği tahmin edilemez; tahmin edilmesi, veride bulunmayan müşteriler için alışveriş geçmişi üretmek anlamına gelir. Bunun yerine kimliği olan ve olmayan faturalar karşılaştırılmakta, bir faturanın kimliksiz olma olasılığı lojistik regresyonla modellenmektedir. Eksiklik yapısaldır: bir faturanın ya tüm satırlarında kimlik vardır ya da hiçbirinde yoktur.

**Dönüşümler.** Pozitif ve sağa çarpık değişkenlere (Quantity, UnitPrice, Monetary, sepet tutarı) logaritma uygulanmaktadır. Ters hiperbolik sinüs (IHS) yalnızca sıfır ya da negatif değer alabilen değişkenlerde, örneğin iadeler düşüldükten sonraki net Monetary'de kullanılmaktadır.

## Ön betimsel bulgular

Ana analiz öncesindeki ilk sonuçlar `Notebooks/00_Baseline_Descriptive.py` ile elde edilmiştir. Net ciro = satışlar − iadeler; brüt ciro = yalnızca satışlar.

| Ölçü | Sonuç |
| --- | --- |
| Temizlik sonrası net ciro | £9,77 milyon (brüt £10,25 milyon) |
| Kimliği bilinen müşteri/ürün | 4.362/3.914 |
| Kimliği bilinen müşterilerin en büyük %10'unun ciro payı | %60 (net)/%61 (brüt) |
| Cironun %80'ini oluşturan müşteri oranı | %27 |
| Ürünlerin en büyük %20'sinin ciro payı | %78 (net ve brüt) |
| CustomerID'si eksik satırların satır/net ciro payı | %25/%15 |
| İngiltere'nin net ciro payı | %85 (kimliği bilinen müşterilerde %82) |
| İadelerin brüt ciroya oranı | %4,6 (dakikalar içinde iptal edilen iki sipariş hariç %2,3) |

Müşteri ve ürün yoğunlaşması net ile brüt ciro arasında neredeyse değişmemektedir. İade oranı ile Aralık 2011 ve Ocak 2011 rakamları ise dakikalar içinde iptal edilen iki siparişe güçlü biçimde bağlıdır.

## Yöntemler ve araçlar

- **SQL (PostgreSQL 16):** verinin yüklenmesi, temizleme kurallarının gösterge sütunlarıyla uygulanması, analiz tablolarının view olarak kurulması ve CSV'ye aktarılması
- **Python:** pandas, NumPy, SciPy, statsmodels, scikit-learn (Gauss karışım modeli), lifelines (Kaplan–Meier), PyMC-Marketing (BG/NBD, Gamma–Gamma)
- **Jupyter** notebook'ları: betimsel ve çıkarımsal analiz
- **Power BI:** gösterge paneli (dashboard)

### Gösterge paneli (planlanan)

| Sayfa | İçerik | Hipotezler |
| --- | --- | --- |
| Genel bakış | Ciro, müşteri, fatura ve ortalama sepet; aylık ciro; İngiltere/yurt dışı ve toptancı/perakende kırılımları | H1, H3 |
| Ürün | Pareto eğrisi, ABC sınıfları, fiyat dilimlerine göre ciro, özel gün ürünlerinin haftalık satışı | H4–H7 |
| Müşteri değeri | Kohort elde tutma ısı haritası, CLV'ye göre müşteri sıralaması, kayıp riski taşıyan yüksek cirolu müşteriler | H8, H9 |

## Klasör yapısı

```
Online_Retail_Analysis/
├── Data/
│   ├── Raw/                         # Online_Retail.xlsx and .csv – GitHub'a yüklenmez (bkz. .gitignore)
│   └── Processed/                   # SQL/04'ün dışa aktardığı CSV tabloları – GitHub'a yüklenmez
├── SQL/                             # yükleme, temizleme kuralları ve analiz tabloları
│   ├── 00_Convert_Xlsx_To_Csv.py
│   ├── 01_Create_And_Load.sql
│   ├── 02_Flags_And_Cleaning.sql
│   ├── 03_Analysis_Views.sql
│   └── 04_Export_Tables.sql
├── Notebooks/
│   ├── 00_Baseline_Descriptive.py
│   ├── 01_Descriptive_Analysis.ipynb
│   ├── 02_Hypothesis_Tests.ipynb
│   └── 03_Cohort_CLV.ipynb
├── Dashboard/                       # Power BI dosyası, ekran görüntüleri ve PDF çıktısı
├── Reports/                         # analiz planı ve nihai rapor (EN/TR)
├── .gitignore
├── README.md
├── README.tr.md
└── requirements.txt
```

## Yeniden üretme

Tüm komutlar repo kök klasöründen çalıştırılır.

1. `Online Retail.xlsx` dosyası [UCI deposundan](https://archive.ics.uci.edu/dataset/352/online+retail) indirilip `Data/Raw/Online_Retail.xlsx` olarak kaydedilir.
2. Python paketleri kurulur: `pip install -r requirements.txt`
3. PostgreSQL Excel dosyası okuyamadığından dosya CSV'ye çevrilir: `python SQL/00_Convert_Xlsx_To_Csv.py`
4. Veritabanı bir kez oluşturulur: `createdb -U postgres online_retail`
5. SQL script'leri sırayla çalıştırılır:
   ```
   psql -U postgres -d online_retail -f SQL/01_Create_And_Load.sql
   psql -U postgres -d online_retail -f SQL/02_Flags_And_Cleaning.sql
   psql -U postgres -d online_retail -f SQL/03_Analysis_Views.sql
   psql -U postgres -d online_retail -f SQL/04_Export_Tables.sql
   ```
   Her script, beklenen değerleri yorum satırlarında yazılı olan bir kontrol sorgusuyla bitmektedir.
6. `Notebooks/` klasöründeki dosyalar numara sırasıyla çalıştırılır; notebook'lar `Data/Processed/` içindeki CSV tablolarını okumaktadır.

Veri dosyaları bu repoda tutulmamaktadır: veri seti UCI'dan serbestçe indirilebilmekte, işlenmiş tabloların tamamı SQL script'leri tarafından ham dosyadan yeniden üretilmektedir.

## Yol haritası

- [x] Analiz planı: iş sorusu, hipotezler, değişkenler, temizleme kuralları
- [x] Ön betimsel inceleme
- [x] Veri hazırlığı ve değişken türetme (SQL)
- [ ] Betimsel istatistik, eksiklik analizi, toptancı eşiği
- [ ] Hipotez testleri H1–H7
- [ ] Kohort analizi ve CLV (H8, H9)
- [ ] Power BI gösterge paneli
- [ ] Nihai rapor (İngilizce ve Türkçe)

## Kısıtlar

- **Maliyet verisi yoktur:** kâr değil, ciro analiz edilmektedir.
- **Tek firma:** sonuçlar pazarı değil, firmanın kendi satışlarını yansıtmaktadır.
- **Bir yıllık veri:** mevsimsellik trendden ayrılamamakta, Aralık 2011 kısmi olarak yer almaktadır.
- **Sistematik kimlik eksikliği:** müşteri düzeyindeki sonuçlar, net cironun yaklaşık %85'ini oluşturan kimliği bilinen müşterileri temsil etmektedir.
- **İngiltere ağırlığı:** yurt dışı alt örneklemleri küçük olduğundan karşılaştırma ülke düzeyinde değil, İngiltere/yurt dışı düzeyinde yapılmaktadır.
- **H2 nedensel değildir:** fiyat–miktar ilişkisi fiyatlandırma yapısının bir tarifidir.
- **Anahtar kelimeye dayalı etiketleme:** özel gün ürünleri açıklamalardan etiketlenmektedir. Sevgililer Günü, Cadılar Bayramı ve Anneler Günü çok az üründe geçtiğinden H7 ağırlıklı olarak Noel ve Paskalya'ya dayanmaktadır.
- **CLV test dönemi:** test dönemi yılın en yoğun aylarına denk geldiğinden modellerin işlem sayılarını düşük tahmin etmesi beklenmekte, doğruluk sıralama uyumuyla değerlendirilmektedir.
- **Kargo ve ücretler:** posta, taşıma ve ücret kalemlerinin maliyeti ürün cirosundan ayrıştırılamadığından bu kalemler dışlanmış, yalnızca ürün cirosu incelenmiştir.

## Veri kaynağı ve lisans

Chen, D. (2015). *Online Retail* [Veri seti]. UCI Machine Learning Repository. https://doi.org/10.24432/C5BW33. [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) lisansıyla yayımlanmıştır.

Tanıtım makalesi: Chen, D., Sain, S. L., & Guo, K. (2012). Data mining for the online retail industry: A case study of RFM model-based customer segmentation using data mining. *Journal of Database Marketing and Customer Strategy Management*, 19(3).

## Yazar

**Yusuf Onur Şimşek** · [LinkedIn](https://www.linkedin.com/in/yusuf-onur-simsek) · [GitHub](https://github.com/yusufosimsek)
