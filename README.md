# Retail Sales Analytics Dashboard

Gulnozaning Junior Data Analyst portfoliosi uchun 01-loyiha. Hisobot narx yoki chegirmani qayta ko‘rib chiqish uchun tushumi yuqori, foydasi past yoki manfiy mahsulotlarni topadi. Rahbar natijani davr, hudud, toifa va segment bo‘yicha ko‘rishi mumkin.

## Hisobot sahifalari

| Sahifa | Javob beradigan savol |
| --- | --- |
| [Umumiy natijalar](screenshots/01_overview.png) | Oylik tushum va foyda birga o‘zgaryaptimi? Qaysi hudud marjasi past? |
| [Mahsulot va hudud](screenshots/02_products.png) | Dona va tushum bo‘yicha qaysi mahsulotlar yetakchi? Hudud ichida qaysi kichik toifa zarar ko‘rgan? |
| [Chegirma va zarar](screenshots/03_discount.png) | Chegirma guruhlarida foyda, marja va buyurtmalar qanday? Qaysi mahsulotlarning jami foydasi manfiy? |

To‘liq davrda tushum **2 297 200,86**, foyda **286 397,02**, marja **12,47%**. [Bir betlik xulosa](reports/summary.md) kuzatuvlar, SQL so‘rovlari va tavsiyalarni beradi. [Ma’lumot manbasi](data/source.md) CSV versiyasi, litsenziya, kodlash va sana oralig‘ini ko‘rsatadi. Superstore o‘quv uchun yaratilgan xayoliy kompaniya.

## Ishga tushirish

Windows’da Power BI Desktop, Windows Excel 2016 yoki keyingi nashr (Power Query va Data Model bilan), PostgreSQL 16+ va Python 3.10+ kerak. Quyidagi buyruqlarni repozitoriy ildizidan PowerShell’da bajaring. `psql` va `createdb` PATH’da bo‘lmasa, PostgreSQL `bin` jildidagi to‘liq yo‘lni ishlating.

1. [Kaggle Superstore v1](https://www.kaggle.com/datasets/vivek468/superstore-dataset-final) arxividan `Sample - Superstore.csv` faylini `data/raw/` jildiga o‘zgartirmay joylang.
2. Maxsus bo‘sh baza yarating. `postgres` o‘rniga baza yaratish huquqiga ega PostgreSQL foydalanuvchisini ko‘rsatishingiz mumkin. Parolni PostgreSQL so‘raganda kiriting.
3. CSV’ni tayyorlang, SQL import va eksportni bajaring.

```powershell
createdb -h localhost -U postgres retail_analytics
python scripts/prepare.py "data/raw/Sample - Superstore.csv"
psql -X -h localhost -U postgres -d retail_analytics -f sql/run.psql
psql -X -h localhost -U postgres -d retail_analytics -f sql/export.psql
```

`run.psql` 01–05 skriptlarini bitta tranzaksiyada bajaradi. Qayta import oldingi jadvallarni almashtiradi. Shu sababli bu loyihaga ajratilgan bazadan foydalaning. `rejected_sales.csv` ajratilgan yozuvlar va sabablarni ko‘rsatadi. `input.json` asl fayl xeshi va satrlar sonini yozadi.

Import bir xil Row ID takrorlansa, shu ID uchun barcha yozuvlarni ajratadi. Order ID takrorlari tabiiy va saqlanadi. CSV ustuni yetishmasa yoki qo‘shtirnoqlar buzilib, yozuv chegarasini aniqlab bo‘lmasa, tayyorlash xato bilan to‘xtaydi. Taniqsiz hudud `Unknown` sifatida alohida sanaladi.

4. Tayyor hisobotni ko‘rish uchun `dashboard/retail.pbix` faylini oching. Model yoki sahifalarni repozitoriydan tiklash uchun `dashboard/retail.pbip` loyihasini oching. Papka o‘zgargan bo‘lsa, **Transform data → Edit parameters** orqali `RetailDataFolder` ni yangi `data/processed` jildiga yo‘naltiring. **Home → Refresh** ni bosing. [Model va vizuallar](dashboard/model.md).
5. Excel nazorat faylini oching. Papka ko‘chgan bo‘lsa, **Data → Queries & Connections → SalesData → Edit → Advanced Editor** orqali `InputPath` qiymatini yangi `sales_detail.csv` manziliga yangilang. Keyin **Data → Refresh All** ni bosing. `Pivot` varag‘ida davr, hudud, toifa va segmentni tanlang. `Nazorat` varag‘i umumiy va 2017-yil noyabr West kesimidagi Excel hamda SQL natijalarini solishtiradi. Yangi SQL natijalari bilan qayta tuzish uchun `excel/build-control.ps1` skriptini bajaring. Skript mavjud `control.xlsx`ni ustidan yozishdan oldin to‘xtaydi.

## Ko‘rsatkichlar

| Ko‘rsatkich | Hisob |
| --- | --- |
| Tushum | `SUM(sales)`. Sales satrning tayyor summasi |
| Foyda | `SUM(profit)`. Manba ko‘rsatkichi |
| Marja | Jami foyda / jami tushum |
| Buyurtmalar | Kesimdagi noyob `order_id` lar |
| Dona | `SUM(quantity)` |
| O‘rtacha chek | Jami tushum / noyob buyurtmalar |

Nol bo‘luvchida nisbat bo‘sh qoladi. Hisoblar asl aniqlikda saqlanadi va pul qiymatlari ko‘rsatishda ikki kasrga yaxlitlanadi. Chegirma guruhlari 0%, (0%, 10%], (10%, 20%] va (20%, 100%]. Noyob buyurtmalar soni alohida guruhlar bo‘yicha qo‘shilmaydi. Top 10 tengligida mahsulot kaliti tanlovni aniqlaydi.

## SQL va nazorat

`sql/queries.psql` fayli umumiy KPI, oylik trend, hudud marjasi, ikkita Top 10, hudud va kichik toifa matritsasi, chegirma hamda jami zarar so‘rovlarini beradi. Istalgan kesim uchun:

```sql
SELECT * FROM retail.metrics('2017-11-01', '2017-11-30', 'West');
CREATE TEMP VIEW selected_sales AS
SELECT * FROM retail.filtered_sales('2017-11-01', '2017-11-30', 'West');
```

`psql` sessiyasida vaqtinchalik ko‘rinish bilan `\i sql/queries.psql` ni bajaring. `reports/checks.csv` o‘lchovlar bo‘yicha tekshiruv holatini saqlaydi.

Power BI’da `dashboard/check.dax` so‘rovini **DAX query view** orqali ishga tushiring. Windows’da PowerShell 7 va ochiq Power BI modeli bo‘lsa, mahalliy Analysis Services portini `dashboard/check-model.ps1 -Port <port>` buyrug‘iga bering. Keyin `python scripts/reconcile.py` SQL, asl CSV bo‘yicha mustaqil hisob, Excel va Power BI qiymatlarini yangidan solishtiradi.

Excel nazorat varag‘i beshta qiymatni Data Model’dan `CUBEVALUE` orqali oladi. O‘rtacha chek shu varaqdagi tushum va buyurtmalar sonidan hisoblanadi. PivotTable’da oltita o‘lchov, jumladan `DISTINCTCOUNT` asosidagi buyurtmalar soni bor.

Uch satrli sinovni maxsus `retail_sample` bazasida bajaring. Staging yo‘li bir xil bo‘lgani uchun sinovdan so‘ng asosiy CSV’ni qayta tayyorlang.

```powershell
createdb -h localhost -U postgres retail_sample
python scripts/prepare.py data/sample/test.csv --encoding utf-8
psql -X -h localhost -U postgres -d retail_sample -f sql/run.psql -f sql/sample_check.psql
python scripts/prepare.py "data/raw/Sample - Superstore.csv"
```

Tekshiruvda uch satrli misol, bo‘sh kesim, qayta import va takrorlangan Row ID, yaroqsiz sana, bo‘sh foyda hamda noma’lum hududli holatlar ishlatildi.

Asl CSV, mahalliy eksportlar, keshlar va ulanish sirlari Git’dan chiqarilgan. Portfolio uchun SQL, DAX, Power BI loyiha ta’riflari, hujjatlar va jamlangan natijalar saqlanadi.
