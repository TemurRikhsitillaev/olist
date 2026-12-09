# S2T — правила загрузки в core

## core.dim_date

**Гранулярность.** Одна строка на календарный день.

**Период.** С 2016-09-04 по 2018-11-12 включительно.

| Поле в core | Тип | Источник | Правило | Что считается ошибкой |
|---|---|---|---|---|
| `date` | `date` | `generate_series` | Сгенерировать по одной дате в день. Дата — первичный ключ. | Пропуск или повтор даты |
| `year` | `smallint` | `date` | Извлечь год | `NULL` |
| `month` | `smallint` | `date` | Извлечь номер месяца | `NULL` или значение вне 1–12 |
| `iso_day_of_week` | `smallint` | `date` | Извлечь ISO-номер дня недели: понедельник — 1, воскресенье — 7 | `NULL` или значение вне 1–7 |
| `is_weekend` | `boolean` | `iso_day_of_week` | `true` для 6 и 7, иначе `false` | `NULL` или несоответствие дню недели |

**Повторная загрузка.** Существующие даты пропускаются.

**Проверка после загрузки.** 800 уникальных дат. Минимум — 2016-09-04,
максимум — 2018-11-12

---

## core.dim_geo

**Гранулярность.** Одна строка это почтовый префикс.

**Группировка.** Группировка происходит по почтовому префиксу.

| Поле в core | Тип | Источник | Правило | Что считается ошибкой |
|---|---|---|---|---|
|`zip_code_prefix`|`text`|`stg.geolocation.geolocation_zip_code_prefix`|Первичный ключ.|Пропуск или повтор|
|`latitude`|`double precision`|`stg.geolocation.geolocation_lat`|Исходный text приводится к numeric, считается среднее, результат приводится к double precision|NULL|
|`longitude`|`double precision`|`stg.geolocation.geolocation_lng`|Исходный text приводится к numeric, считается среднее, результат приводится к double precision|NULL|
|`state`|`text`|`stg.geolocation.geolocation_state`|Берётся самый частый штат|NULL|
|`city`|`text`|`stg.geolocation.geolocation_city`|Берётся самый частый город|NULL|

**Повторная загрузка.** Существующие почтовые префиксы пропускаются.

**Проверка после загрузки.** 19015 уникальных префиксов зип кода.

---

## core.dim_seller

**Гранулярность.** Одна строка на одного продавца.

| Поле в core | Тип | Источник | Правило | Что считается ошибкой |
|---|---|---|---|---|
|`seller_sk`|`bigint`|`GENERATED ALWAYS AS IDENTITY`|Генерируется автоматически. Первичный ключ.|Повтор или NULL|
|`seller_id`|`text`|`stg.sellers.seller_id`|Берётся исходный text|Повтор или NULL|
|`zip_code_prefix`|`text`|`stg.sellers.seller_zip_code_prefix`|Берётся исходный text|NULL|
|`state`|`text`|`stg.sellers.seller_state`|Берётся исходный text|NULL|
|`city`|`text`|`stg.sellers.seller_city`|Берётся исходный text|NULL|

**Повторная загрузка.** Существующие продавцы пропускаются.

**Проверка после загрузки.** 3 095 уникальных продавцов.

---

## core.dim_product

**Гранулярность.** Одна строка на одного продукта.

| Поле в core | Тип | Источник | Правило | Что считается ошибкой |
|---|---|---|---|---|
|`product_sk`|`bigint`|`GENERATED ALWAYS AS IDENTITY`|Генерируется автоматически. Первичный ключ.|Повтор или NULL|
|`product_id`|`text`|`stg.products.product_id`|Берётся исходный text|Повтор или NULL|
|`category_name`|`text`|`stg.products.product_category_name`|Берётся исходный text|NULL допустим.|
|`name_length`|`integer`|`stg.products.product_name_lenght`|Исходный text приводится к integer|NULL допустим. Ошибка — непустое значение, которое не приводится к integer|
|`description_length`|`integer`|`stg.products.product_description_lenght`|Исходный text приводится к integer|NULL допустим. Ошибка — непустое значение, которое не приводится к integer|
|`photos_qty`|`integer`|`stg.products.product_photos_qty`|Исходный text приводится к integer|NULL допустим. Ошибка — непустое значение, которое не приводится к integer|
|`weight_g`|`integer`|`stg.products.product_weight_g`|Исходный text приводится к integer|NULL допустим. Ошибка — непустое значение, которое не приводится к integer|
|`length_cm`|`integer`|`stg.products.product_length_cm`|Исходный text приводится к integer|NULL допустим. Ошибка — непустое значение, которое не приводится к integer|
|`height_cm`|`integer`|`stg.products.product_height_cm`|Исходный text приводится к integer|NULL допустим. Ошибка — непустое значение, которое не приводится к integer|
|`width_cm`|`integer`|`stg.products.product_width_cm`|Исходный text приводится к integer|NULL допустим. Ошибка — непустое значение, которое не приводится к integer|

**Повторная загрузка.** Существующие продукты пропускаются.

**Проверка после загрузки.** 32 951 уникальных продуктов.

---

## core.dim_customer

**Гранулярность.** Одна строка — клиент в контексте одного заказа, не человек.

| Поле в core | Тип | Источник | Правило | Что считается ошибкой |
|---|---|---|---|---|
|`customer_sk`|`bigint`|`GENERATED ALWAYS AS IDENTITY`|Генерируется автоматически. Первичный ключ.|Повтор или NULL|
|`customer_id`|`text`|`stg.customers.customer_id`|Берётся исходный text|Повтор или NULL|
|`customer_unique_id`|`text`|`stg.customers.customer_unique_id`|Берётся исходный text|NULL|
|`zip_code_prefix`|`text`|`stg.customers.customer_zip_code_prefix`|Берётся исходный text|NULL|
|`state`|`text`|`stg.customers.customer_state`|Берётся исходный text|NULL|
|`city`|`text`|`stg.customers.customer_city`|Берётся исходный text|NULL|

**Повторная загрузка.** Существующие клиент в контексте одно заказа пропускаются.

**Проверка после загрузки.** 99 441 клиентов в контексте одного заказа. 96 096 уникальных пользователей.

---

## core.fct_order

**Гранулярность.** Одна строка — один заказ.

| Поле в core | Тип | Источник | Правило | Что считается ошибкой |
|---|---|---|---|---|
|`order_id`|`text`|`stg.orders.order_id`|Берётся исходный text|Повтор или NULL|
|`customer_id`|`text`|`stg.orders.customer_id`|Берётся исходный text|Повтор или NULL или отсутствие соответствующего клиента в `core.dim_customer`|
|`status`|`text`|`stg.orders.order_status`|Берётся исходный text|NULL|
|`purchase_at`|`timestamp`|`stg.orders.order_purchase_timestamp`|Исходный text приводится к timestamp|NULL|
|`approved_at`|`timestamp`|`stg.orders.order_approved_at`|Исходный text приводится к timestamp|NULL допустим|
|`delivered_carrier_at`|`timestamp`|`stg.orders.order_delivered_carrier_date`|Исходный text приводится к timestamp|NULL допустим|
|`delivered_customer_at`|`timestamp`|`stg.orders.order_delivered_customer_date`|Исходный text приводится к timestamp|NULL допустим|
|`estimated_delivery_date`|`date`|`stg.orders.order_estimated_delivery_date`|Исходный text приводится к date|NULL|

**Повторная загрузка.** Существующие заказ пропускаются.

**Проверка после загрузки.** 99 441 уникальных заказов.

---

## core.fct_order_item

**Гранулярность.** Одна строка — одна единица товара в заказе. Если заказано несколько единиц одного товара, каждая хранится отдельной строкой.

**Первичный ключ.** Пара `order_id` и `order_item_id`. Номер позиции может повторяться в разных заказах.

| Поле в core | Тип | Источник | Правило | Что считается ошибкой |
|---|---|---|---|---|
| `order_id` | `text` | `stg.order_items.order_id` | Переносится из источника. Внешний ключ на `core.fct_order.order_id`. | `NULL` или отсутствие соответствующего заказа |
| `order_item_id` | `integer` | `stg.order_items.order_item_id` | Приводится к `integer`. Номер позиции внутри заказа. | `NULL`, значение не приводится к `integer` или этот номер уже встречается в том же заказе |
| `product_id` | `text` | `stg.order_items.product_id` | Переносится из источника. Внешний ключ на `core.dim_product.product_id`. | `NULL` или отсутствие соответствующего товара |
| `seller_id` | `text` | `stg.order_items.seller_id` | Переносится из источника. Внешний ключ на `core.dim_seller.seller_id`. | `NULL` или отсутствие соответствующего продавца |
| `shipping_limit_date` | `timestamp` | `stg.order_items.shipping_limit_date` | Приводится к `timestamp` с сохранением даты и времени. | `NULL` или значение не приводится к `timestamp` |
| `price` | `numeric` | `stg.order_items.price` | Приводится к `numeric`. Хранится цена одной позиции. | `NULL` или значение не приводится к `numeric` |
| `freight_value` | `numeric` | `stg.order_items.freight_value` | Приводится к `numeric`. Хранится стоимость доставки для позиции. | `NULL` или значение не приводится к `numeric` |

**Повторная загрузка.** Позиция пропускается, если пара `order_id` и `order_item_id` уже есть в таблице.

**Проверка после загрузки.** Ожидается 112 650 строк и столько же уникальных пар `order_id` и `order_item_id`.

---

## core.fct_payment

**Гранулярность.** Одна строка — одна платёжная операция. У одного заказа может быть несколько платежей.

**Первичный ключ.** Пара `order_id` и `sequential`. Номер операции может повторяться в разных заказах.

| Поле в core | Тип | Источник | Правило | Что считается ошибкой |
|---|---|---|---|---|
| `order_id` | `text` | `stg.order_payments.order_id` | Переносится из источника. Внешний ключ на `core.fct_order.order_id`. | `NULL` или отсутствие соответствующего заказа |
| `sequential` | `integer` | `stg.order_payments.payment_sequential` | Приводится к `integer`. Номер операции внутри заказа. | `NULL`, значение не приводится к `integer` или этот номер уже встречается в том же заказе |
| `type` | `text` | `stg.order_payments.payment_type` | Способ оплаты переносится как есть, включая `not_defined`. | `NULL` |
| `installments` | `integer` | `stg.order_payments.payment_installments` | Приводится к `integer`. Число взносов по операции. | `NULL` или значение не приводится к `integer` |
| `value` | `numeric` | `stg.order_payments.payment_value` | Приводится к `numeric`. Хранится сумма платёжной операции. | `NULL` или значение не приводится к `numeric` |

**Повторная загрузка.** Операция пропускается, если пара `order_id` и `sequential` уже есть в таблице.

**Проверка после загрузки.** 103 886 строк и 103 886 уникальных пар `order_id` и `sequential`.

---

## core.fct_review

**Гранулярность.** Одна строка — один отзыв в привязке к одному заказу.

**Первичный ключ.** Пара `review_id` и `order_id`. `review_id` в источнике не уникален — 814 повторов на 99 224 строки, поэтому первичный ключ составной.

| Поле в core | Тип | Источник | Правило | Что считается ошибкой |
|---|---|---|---|---|
| `review_id` | `text` | `stg.order_reviews.review_id` | Переносится из источника. Часть составного ключа. | `NULL` или повтор пары `review_id` и `order_id` |
| `order_id` | `text` | `stg.order_reviews.order_id` | Переносится из источника. Внешний ключ на `core.fct_order.order_id`. | `NULL` или отсутствие соответствующего заказа |
| `score` | `smallint` | `stg.order_reviews.review_score` | Приводится к `smallint`. Ожидается оценка от 1 до 5. | `NULL` или значение не приводится к `smallint`. Значение вне 1–5 считается нарушением правила качества. |
| `comment_title` | `text` | `stg.order_reviews.review_comment_title` | Переносится из источника. | `NULL` допустим |
| `comment_message` | `text` | `stg.order_reviews.review_comment_message` | Переносится из источника. | `NULL` допустим |
| `creation_date` | `timestamp` | `stg.order_reviews.review_creation_date` | Приводится к `timestamp` с сохранением даты и времени. | `NULL` или значение не приводится к `timestamp` |
| `answer_timestamp` | `timestamp` | `stg.order_reviews.review_answer_timestamp` | Приводится к `timestamp` с сохранением даты и времени. | `NULL` или значение не приводится к `timestamp` |

**Повторная загрузка.** Строка пропускается, если пара `review_id` и `order_id` уже есть в таблице.

**Проверка после загрузки.** 99 224 строки и 99 224 уникальные пары `review_id` и `order_id`.
