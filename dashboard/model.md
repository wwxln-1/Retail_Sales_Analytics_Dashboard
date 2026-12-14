# Power BI modeli

`FactSales` da har bir yozuv bitta buyurtma pozitsiyasi. `DimDate`, `DimProduct` va `DimRegion` FactSales bilan 1:* bog‘lanadi. Filtr faqat o‘lcham jadvalidan FactSales’ga o‘tadi.

| Jadval | Kalit va maydonlar |
| --- | --- |
| FactSales | row_id birlamchi kalit. order_id matn. Segment, savdo, foyda, dona, chegirma |
| DimDate | order_date. Manbadagi ilk va oxirgi sana orasidagi har bir kun. year_month month_sort bo‘yicha saralanadi |
| DimProduct | product_key. Product ID, nom, toifa va kichik toifa kombinatsiyasi. Nom farqlari saqlanadi |
| DimRegion | region_key. Hudud va shtat kombinatsiyasi |

`measures.dax` KPI, bo‘sh tanlov, Top 10 va zarar o‘lchovlarini saqlaydi. Tushum va foyda Power Query’ning to‘rt kasrli fixed decimal turida import qilinadi. Bu Kaggle v1 faylidagi aniqlikni qamraydi. Uch sahifada oy, hudud, toifa va segment filtrlari bor. Excel nazorati Power Query orqali SQL’dagi tekshirilgan eksportni o‘qiydi va o‘lchovlarni o‘z Data Model’ida hisoblaydi.

Power BI’ning inglizcha interfeysida **Clear all slicers** tugmasi filtrlarni tozalaydi. Top 10 kartalarida pastki mahsulotlarni ko‘rish uchun diagrammani pastga aylantiring. Oylik diagrammalar bir xil davr kesimida ishlaydi va to‘liq davrni gorizontal aylantirish orqali ko‘rsatadi.

## Yangilash va qayta yaratish

1. `sql/run.psql` va `sql/export.psql` ni bajaring.
2. Power BI Desktop’da `RetailDataFolder` parametrini tekshiring va **Refresh** ni bosing.
3. Zarur bo‘lsa, PBIP ta’riflarini boshqa jildga yozish uchun `python dashboard/build_project.py --output C:/temp/retail-pbi` ni bajaring.

Manba oy chegaralarida 2014-yil yanvar va 2017-yil dekabr qisman qamralgan. Agar vizuallar tahrir qilinsa, yangilangan hisobotni PBIP ko‘rinishida saqlang. Power BI ma’lumot keshli PBIX’ni mahalliy saqlash mumkin.

[Microsoft Power BI Desktop loyihalari](https://learn.microsoft.com/en-us/power-bi/developer/projects/projects-overview)
