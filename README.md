# Курсовая работа: Система отслеживания гибридного графика работы

Этот проект представляет собой систему для анализа данных о посещаемости офиса сотрудниками, работающими в гибридном формате. Система включает в себя:

*   **OLTP (Online Transaction Processing) базу данных** для сбора и хранения операционных данных.
*   **DWH (Data Warehouse)** для аналитической обработки и хранения исторических данных.
*   **ETL (Extract, Transform, Load) процессы** для переноса данных из OLTP в DWH.
*   **Python-скрипт** для генерации тестовых данных.
*   **SQL-запросы** для анализа данных.
*   **Отчет в Power BI** для визуализации результатов.

## Структура проекта

*   `1.1_OLTP_tables.sql`: Скрипт для создания таблиц OLTP базы данных.
*   `1.1_OLTP_ETL.sql`: Скрипт с ETL-процедурами для загрузки данных в OLTP.
*   `2.1_OLAP_tables.sql`: Скрипт для создания таблиц DWH.
*   `2.2_OLAP_ETL.sql`: Скрипт с ETL-процедурами для загрузки данных из OLTP в DWH.
*   `3_Queries.sql`: Примеры аналитических запросов к OLTP и DWH.
*   `generate_mock_data.py`: Скрипт для генерации тестовых данных в формате CSV.
*   `Report.pbix`: Файл отчета Power BI.
*   `data/`: Папка с сгенерированными CSV-файлами.

## Как это работает

### 1. Генерация данных

Скрипт `generate_mock_data.py` создает набор CSV-файлов с данными о сотрудниках, посещениях, отсутствиях и т.д. за 2025 год (4 квартала).

Для генерации данных выполните команду:

```bash
python generate_mock_data.py
```

### 2. Загрузка данных в OLTP

Данные из CSV-файлов загружаются в OLTP-базу с помощью мастер-процедуры `hybrid_tracker.run_full_oltp_etl` из файла `1.1_OLTP_ETL.sql`. Изначально загружаются данные за первые три квартала.

**Важно:** Замените `'/path/to/your/CourseWork/'` на абсолютный путь к папке проекта.

**Квартал 1:**
```sql
CALL hybrid_tracker.run_full_oltp_etl(
    p_users_csv      := '/path/to/your/CourseWork/data/users.csv',
    p_calendar_csv   := '/path/to/your/CourseWork/data/calendar_days.csv',
    p_trackers_csv   := '/path/to/your/CourseWork/data/trackers.csv',
    p_schedules_csv  := '/path/to/your/CourseWork/data/tracker_schedules.csv',
    p_quotas_csv     := '/path/to/your/CourseWork/data/q1/quotas_q1.csv',
    p_attendance_csv := '/path/to/your/CourseWork/data/q1/attendance_logs_q1.csv',
    p_absence_csv    := '/path/to/your/CourseWork/data/q1/absence_logs_q1.csv',
    p_notes_csv      := '/path/to/your/CourseWork/data/q1/user_notes_q1.csv'
);
```

**Квартал 2:**
```sql
CALL hybrid_tracker.run_full_oltp_etl(
    p_users_csv      := '/path/to/your/CourseWork/data/users.csv',
    p_calendar_csv   := '/path/to/your/CourseWork/data/calendar_days.csv',
    p_trackers_csv   := '/path/to/your/CourseWork/data/trackers.csv',
    p_schedules_csv  := '/path/to/your/CourseWork/data/tracker_schedules.csv',
    p_quotas_csv     := '/path/to/your/CourseWork/data/q2/quotas_q2.csv',
    p_attendance_csv := '/path/to/your/CourseWork/data/q2/attendance_logs_q2.csv',
    p_absence_csv    := '/path/to/your/CourseWork/data/q2/absence_logs_q2.csv',
    p_notes_csv      := '/path/to/your/CourseWork/data/q2/user_notes_q2.csv'
);
```

**Квартал 3:**
```sql
CALL hybrid_tracker.run_full_oltp_etl(
    p_users_csv      := '/path/to/your/CourseWork/data/users.csv',
    p_calendar_csv   := '/path/to/your/CourseWork/data/calendar_days.csv',
    p_trackers_csv   := '/path/to/your/CourseWork/data/trackers.csv',
    p_schedules_csv  := '/path/to/your/CourseWork/data/tracker_schedules.csv',
    p_quotas_csv     := '/path/to/your/CourseWork/data/q3/quotas_q3.csv',
    p_attendance_csv := '/path/to/your/CourseWork/data/q3/attendance_logs_q3.csv',
    p_absence_csv    := '/path/to/your/CourseWork/data/q3/absence_logs_q3.csv',
    p_notes_csv      := '/path/to/your/CourseWork/data/q3/user_notes_q3.csv'
);
```

### 3. Перенос данных в DWH (ETL)

После загрузки данных в OLTP, запускается ETL-процесс для их переноса и трансформации в DWH.

```sql
CALL dwh.run_full_dwh_etl();
```

Этот процесс заполняет таблицы измерений и фактов в DWH.

### 4. Анализ данных и Тестирование

Файл `3_Queries.sql` содержит примеры запросов для анализа данных.

**Тестирование с 4-м кварталом:**
Данные для 4-го квартала сгенерированы, но не загружены в базу данных изначально. Это сделано для того, чтобы можно было протестировать полный цикл работы системы:
1.  Загрузить данные за 4-й квартал, используя `run_full_oltp_etl` с путями к файлам `q4`.
2.  Повторно запустить ETL-процесс `dwh.run_full_dwh_etl()`.
3.  Обновить отчет в Power BI и убедиться, что данные за 4-й квартал корректно отображаются.

### 5. Визуализация

Отчет `Report.pbix` в Power BI подключается к DWH. Изначально он показывает данные за 3 квартала. После загрузки данных за 4-й квартал и обновления DWH, отчет можно обновить, чтобы увидеть полную картину за год.
