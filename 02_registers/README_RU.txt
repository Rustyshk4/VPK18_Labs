Регистровое пространство по примеру преподавателя
Запуск из корня общего комплекта: do run_registers.do
Ожидается PASS tb_des_regs: 79 checks. Скрипт выполняет 3 мкс и сохраняет модель.
Сгенерированные SV, RDL и wrapper не менялись относительно проверенного варианта.
Менялось только завершение теста: по умолчанию без $finish, с флагом all_done.
Текстовая запись Transcript отключена, сам вывод на экране остаётся.
rdl/des_control_rf.rdl — regfile; rdl/des_regs.rdl — addrmap.
Генерация: .venv\Scripts\python.exe scripts/generate.py --mem-depth 256
Проверка: .venv\Scripts\python.exe scripts/validate.py
Основные версии пакетов совпадают с архивом преподавателя; см. requirements.txt.
Avalon использует адрес слова, карта Excel/HTML — байтовые смещения.
RAM/FIFO и управление пакетами в этот отдельный проект не включены.
