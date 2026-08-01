import undetected_chromedriver as uc
from selenium.webdriver.common.by import By
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC
from openai import OpenAI  # Đổi sang dùng thư viện OpenAI
import time
import json
import os
from dotenv import load_dotenv

# Load environment variables from .env file
load_dotenv()
CHATGPT_KEY = os.getenv("CHATGPT_KEY")
# Sửa lỗi WinError 6 (The handle is invalid) khi tắt trình duyệt trên Windows
uc.Chrome.__del__ = lambda self: None 

# Khởi tạo Client GPT với ckey.vn 
client = OpenAI(
    api_key=CHATGPT_KEY,
    base_url="https://api.xah.io/v1"                    
)

def clean_json_string(s):
    """Làm sạch chuỗi JSON phản hồi từ AI (loại bỏ markdown block if any)."""
    s = s.strip()
    if s.startswith("```json"):
        s = s[7:]
    elif s.startswith("```"):
        s = s[3:]
    if s.endswith("```"):
        s = s[:-3]
    return s.strip()

def get_chrome_version_windows():
    """Tự động dò tìm phiên bản major của Chrome trên Windows Registry."""
    version_main = 150  # Giá trị mặc định nếu không dò được
    try:
        import subprocess
        import re
        cmd = 'reg query "HKEY_CURRENT_USER\\Software\\Google\\Chrome\\BLBeacon" /v version'
        output = subprocess.check_output(cmd, shell=True).decode()
        match = re.search(r'version\s+REG_SZ\s+(\d+)', output)
        if match:
            version_main = int(match.group(1))
    except Exception as e:
        print(f"[Chrome Version Finder] Không thể dò tự động phiên bản Chrome: {str(e)}")
    return version_main

def get_market_prices_batch(product_list):    #Hàm nhận vào một danh sách tên sản phẩm và trả về danh sách kết quả kèm giá.
    options = uc.ChromeOptions()
    options.add_argument('--start-maximized')
    options.add_argument('--disable-popup-blocking')
    
    version_main = get_chrome_version_windows()
    driver = uc.Chrome(options=options, version_main=version_main) 
    results = []
    
    try:
        # Truy cập trang chủ để xử lý Popup địa chỉ
        print("Đang khởi tạo trình duyệt và xử lý popup...")
        driver.get("https://www.bachhoaxanh.com")
        wait = WebDriverWait(driver, 10)
        
        try:
            confirm_btn = wait.until(EC.element_to_be_clickable((By.CSS_SELECTOR, ".user-address .location-button a, #address-pop-confirm, .bhx-confirm-address")))
            confirm_btn.click()
            time.sleep(2)
        except:
            pass

        # Lặp qua từng sản phẩm trong danh sách
        i = 1
        for  product_name in product_list:
            print(f"\n--- Đang xử lý: {product_name} ---")
            search_url = f"https://www.bachhoaxanh.com/tim-kiem?key={product_name.replace(' ', '+')}"
            
            try:
                driver.get(search_url)
                time.sleep(3) # Đợi trang load

                # Lấy nội dung chữ của trang tìm kiếm
                page_text = driver.find_element(By.TAG_NAME, "body").text
                context_text = page_text[:3000] # Lấy 3000 ký tự đầu là đủ thông tin sản phẩm

                # Prompt cho AI
                prompt = f"""
                Nhiệm vụ: Tìm sản phẩm phù hợp nhất với "{product_name}" từ văn bản web bên dưới.
                Trả về JSON: 
                {{
                    "found": true/false,
                    "product_matched": "Tên sản phẩm",
                    "price": số_nguyên
                }}
                Chú ý: Trả về trực tiếp chuỗi JSON thô, KHÔNG bao bọc trong các thẻ markdown ```json hay ```.
                Văn bản: {context_text}
                """

                # Gọi Gemini qua API xah.io
                response = client.chat.completions.create(
                    model='levuphong2909/gemini-3.5-flash-high', 
                    messages=[
                        {"role": "user", "content": prompt}
                    ],
                    response_format={"type": "json_object"}  # Ép phản hồi bằng JSON 
                )

                # Trích xuất nội dung text trả về từ GPT và parse thành JSON
                ai_response_text = response.choices[0].message.content
                cleaned_json = clean_json_string(ai_response_text)
                ai_data = json.loads(cleaned_json)
                
                ai_data["original_query"] = product_name # Lưu lại tên gốc để đối chiếu
                results.append(ai_data)
                
                if ai_data.get("found"):
                    print(f"{i}.Tìm thấy: {ai_data['product_matched']} - Giá: {ai_data['price']}đ")
                else:
                    print(f"{i}.Không tìm thấy giá cho: {product_name}")
                i += 1 
            except Exception as e:
                print(f"Lỗi khi xử lý {product_name}: {e}")
                results.append({"original_query": product_name, "found": False, "error": str(e)})
                i += 1
        return results

    finally:
        print("\nHoàn tất danh sách. Đang đóng trình duyệt...")
        driver.quit()

if __name__ == "__main__": 
    my_products = ["Coca-Cola", "Sữa chua Vinamilk", "Mì Hảo Hảo tôm chua cay"]
    
    final_data = get_market_prices_batch(my_products)
    
    print("\n=== BÁO CÁO TỔNG HỢP ===")
    print(json.dumps(final_data, indent=4, ensure_ascii=False))