import csv
import random
from datetime import date, datetime, timedelta

# Настройки
START_DATE = date(2025, 1, 1)
END_DATE = date(2025, 12, 31)
NUM_USERS = 100


def get_quarter_from_date(d):
    """Возвращает номер квартала для заданной даты."""
    return (d.month - 1) // 3 + 1


def generate_data():
    delta = END_DATE - START_DATE

    calendar = []
    users = []
    trackers = []
    quotas = []
    attendance = []
    notes = []
    schedules = []
    absences = []

    # 1. Генерация календаря с государственными праздниками Польши (2025)
    holidays_2025 = {
        '2025-01-01': 'Nowy Rok',
        '2025-01-06': 'Trzech Króli',
        '2025-04-20': 'Wielkanoc',
        '2025-04-21': 'Poniedziałek Wielkanocny',
        '2025-05-01': 'Święto Pracy',
        '2025-05-03': 'Święto Konstytucji 3 Maja',
        '2025-06-08': 'Zielone Świątki',
        '2025-06-19': 'Boże Ciało',
        '2025-08-15': 'Wniebowzięcie NMP',
        '2025-11-01': 'Wszystkich Świętych',
        '2025-11-11': 'Narodowe Święto Niepodległości',
        '2025-12-25': 'Boże Narodzenie',
        '2025-12-26': 'Drugi dzień Świąt'
    }

    holiday_dates_set = set(holidays_2025.keys())

    for i in range(delta.days + 1):
        d = START_DATE + timedelta(days=i)
        date_str = d.strftime('%Y-%m-%d')

        if date_str in holidays_2025:
            day_type = 'Public_Holiday'
            holiday_name = holidays_2025[date_str]
        else:
            is_weekend = d.weekday() >= 5
            day_type = 'Weekend' if is_weekend else 'Working'
            holiday_name = ''

        calendar.append([date_str, day_type, holiday_name])

    # 2. Генерация пользователей и связанных сущностей
    for i in range(1, NUM_USERS + 1):
        email = f'user_{i}@tracker.com'
        users.append([email, f'Employee {i}', '2025-01-01', 'Europe/Warsaw'])
        trackers.append([email, 'Main Job', 'TRUE'])

        # Квоты: 4 квартала для 2025 года
        for quarter in range(1, 5):
            quotas.append([email, 'Main Job', 2025, quarter, '50.00'])

        # Расписания: Индексы 1-7 (Понедельник - Воскресенье), статусы Office/Remote
        required_days = random.sample([1, 2, 3, 4, 5], 2)  # 2 дня в офисе
        for day_num in range(1, 8):
            work_mode = 'Office' if day_num in required_days else 'Remote'
            schedules.append([email, 'Main Job', day_num, work_mode])

        # Пропуски: Отпуска, больничные и согласованная удаленка
        absence_types = ['Vacation', 'Sick_Leave', 'Remote_Approved']
        num_absences = random.randint(5, 15)
        absence_offsets = random.sample(range(delta.days + 1), num_absences)
        absence_dates_set = set()

        for offset in absence_offsets:
            a_date = START_DATE + timedelta(days=offset)
            if a_date.weekday() < 5 and a_date.strftime('%Y-%m-%d') not in holiday_dates_set:
                date_str = a_date.strftime('%Y-%m-%d')
                absences.append([email, 'Main Job', date_str, random.choice(absence_types)])
                absence_dates_set.add(date_str)

        # Вероятность посещения офиса
        if i <= 30:
            prob = 0.8
        elif i <= 70:
            prob = 0.5
        else:
            prob = 0.2

        # Ежедневные чекины
        for i_day in range(delta.days + 1):
            d = START_DATE + timedelta(days=i_day)
            date_str = d.strftime('%Y-%m-%d')
            is_weekend = d.weekday() >= 5
            is_holiday = date_str in holiday_dates_set

            if date_str in absence_dates_set:
                continue

            attend_prob = 0.05 if (is_weekend or is_holiday) else prob

            if random.random() < attend_prob:
                # Генерация прихода
                hour = random.randint(8, 11)
                minute = random.randint(0, 59)
                if hour == 11 and minute > 30: minute = random.randint(0, 30)
                checkin_time = datetime(d.year, d.month, d.day, hour, minute, 0)

                # Генерация ухода (+8..9 часов)
                checkout_time = checkin_time + timedelta(hours=random.randint(8, 9), minutes=random.randint(0, 45))
                loc_verif = random.choice(['Manual', 'GPS'])

                attendance.append([
                    email,
                    'Main Job',
                    checkin_time.strftime('%Y-%m-%d %H:%M:%S'),
                    checkout_time.strftime('%Y-%m-%d %H:%M:%S'),
                    loc_verif
                ])

                if hour >= 10 and random.random() < 0.3:
                    updated_at = checkin_time + timedelta(minutes=random.randint(5, 120))
                    notes.append([
                        email,
                        'Main Job',
                        date_str,
                        'Traffic jam / Train delayed',
                        updated_at.strftime('%Y-%m-%d %H:%M:%S')
                    ])

    # 3. Сохранение в CSV
    files = {
        'calendar_days.csv': (['Calendar_Date', 'Day_Type', 'Holiday_Name'], calendar),
        'users.csv': (['Email', 'First_Name', 'Registration_Date', 'Timezone'], users),
        'trackers.csv': (['User_Email', 'Tracker_Name', 'Is_Active'], trackers),
        'quotas.csv': (['User_Email', 'Tracker_Name', 'Year_Number', 'Quarter_Number', 'Target_Percentage'], quotas),
        'tracker_schedules.csv': (['User_Email', 'Tracker_Name', 'Day_Of_Week', 'Default_Work_Mode'], schedules),
        'absence_logs.csv': (['User_Email', 'Tracker_Name', 'Absence_Date', 'Absence_Type'], absences),
        'attendance_logs.csv': (
        ['User_Email', 'Tracker_Name', 'Check_In_Timestamp', 'Check_Out_Timestamp', 'Location_Verification'],
        attendance),
        'user_notes.csv': (['User_Email', 'Tracker_Name', 'Note_Date', 'Note_Text', 'Updated_At_Timestamp'], notes)
    }

    # Файлы, которые нужно разделить по кварталам
    files_to_split = {
        'quotas.csv': 3,  # Индекс столбца с номером квартала
        'absence_logs.csv': 2,  # Индекс столбца с датой
        'attendance_logs.csv': 2,  # Индекс столбца с датой и временем
        'user_notes.csv': 2  # Индекс столбца с датой
    }

    for filename, (headers, data) in files.items():
        if filename in files_to_split:
            for quarter_num in range(1, 5):
                quarter_data = []
                col_index = files_to_split[filename]

                for row in data:
                    current_quarter = -1
                    if filename == 'quotas.csv':
                        current_quarter = row[col_index]
                    else:
                        date_str = row[col_index].split(' ')[0]
                        try:
                            file_date = datetime.strptime(date_str, '%Y-%m-%d').date()
                            current_quarter = get_quarter_from_date(file_date)
                        except ValueError:
                            print(f"Warning: Could not parse date '{date_str}' in {filename}. Skipping row.")
                            continue

                    if current_quarter == quarter_num:
                        quarter_data.append(row)

                base, ext = filename.rsplit('.', 1)
                quarter_filename = f"{base}_q{quarter_num}.{ext}"
                with open(quarter_filename, 'w', newline='', encoding='utf-8') as f:
                    writer = csv.writer(f)
                    writer.writerow(headers)
                    writer.writerows(quarter_data)
                    print(f"Сгенерирован файл: {quarter_filename} (Строк: {len(quarter_data)})")
        else:
            with open(filename, 'w', newline='', encoding='utf-8') as f:
                writer = csv.writer(f)
                writer.writerow(headers)
                writer.writerows(data)
                print(f"Сгенерирован файл: {filename} (Строк: {len(data)})")


if __name__ == '__main__':
    generate_data()
