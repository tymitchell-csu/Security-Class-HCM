import pyautogui
import time
import random
from datetime import datetime

def keep_awake():
    keys = ['shift', 'ctrl']
    while True:
        key = random.choice(keys)
        pyautogui.press(key)
        print(f"[{datetime.now().strftime('%Y-%m-%d %H:%M:%S')}] {key.capitalize()} key pressed.")
        sleep_time = random.randint(60, 120)  # Random interval between 60 and 120 seconds
        time.sleep(sleep_time)

if __name__ == "__main__":
    keep_awake()

