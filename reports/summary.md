# Retail Sales Analytics Dashboard

2014-01-03 dan 2017-12-30 gacha bo‘lgan Superstore o‘quv ma’lumotida narx va chegirma bo‘yicha tekshiruvni 20% dan yuqori chegirmali savdolar hamda East hududidagi Cubify printeridan boshlash mumkin. Quyidagi uch kuzatuv to‘liq davrga tegishli. Q3, Q7 va Q8 so‘rovlari [sql/queries.psql](../sql/queries.psql) faylida.

1. **Central hududining marjasi eng past.** Barcha toifa va segmentlarda Central 7,92%, West 14,94% marja ko‘rsatdi. Tafovut 7,02 foiz bandiga teng. SQL Q3, hudud bo‘yicha guruhlash.
2. **20% dan yuqori chegirma guruhi zarar bilan yakunlangan.** Barcha hudud, toifa va segmentlarda ushbu guruhdagi 1 020 ta noyob buyurtma pozitsiyalaridan 362 770,15 tushum va −135 376,06 foyda qayd etildi. Guruh marjasi −37,32%. SQL Q7, to‘rtinchi chegirma guruhi. Bir buyurtma turli chegirma guruhlarida uchrashi mumkin.
3. **Cubify CubeX 3D Printer Double Head Print eng katta jami zarar ko‘rsatgan.** Barcha hudud va segmentlarda `TEC-MA-10000418` mahsuloti 11 099,96 tushum va −8 879,97 foyda qayd etgan. East hududida foyda −9 239,97, Westda esa 360,00 bo‘lgan. SQL Q8. Hududiy tekshiruv uchun `retail.sales_detail` jadvalida shu Product ID bo‘yicha guruhlang.

## Tavsiyalar

1. East hududidagi Cubify printeri pozitsiyalari uchun birlik tannarxi, buyurtma tarkibi va tasdiqlangan chegirmalarni tekshiring. Mahsulot uchun chegirma chegarasini o‘zgartirishdan oldin Westdagi sotuv shartlari bilan solishtiring.
2. Central hududida 20% dan yuqori chegirmalarni kichik sinov orqali qayta ko‘rib chiqing. Taqqoslanadigan mahsulotlar uchun marja, buyurtmalar soni va sotilgan donani kuzating.

**Cheklov.** Chegirma va zarar birga kuzatilgani sababni isbotlamaydi. Hudud, toifa va sotuv sharoitlari natijaga ta’sir qilishi mumkin. Superstore xayoliy kompaniya.
