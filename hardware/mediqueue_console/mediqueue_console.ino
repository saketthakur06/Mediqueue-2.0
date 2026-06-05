/*
 * MediQueue Hardware Console
 * ESP32 + 16x2 LCD (I2C) + DFPlayer Mini + 3 Buttons
 * 
 * Connects to Firebase Realtime Database to manage hospital queue.
 * 
 * Buttons:
 *   NEXT     - Marks current token completed, advances queue
 *   SKIP     - Shifts current token 5 positions back
 *   EMERGENCY - Toggles emergency mode (does NOT touch appointments)
 * 
 * Required Libraries (install via Arduino Library Manager):
 *   - Firebase_ESP_Client (by mobizt)
 *   - LiquidCrystal_I2C
 *   - DFRobotDFPlayerMini
 *   
 * Required: MP3 files on SD card in /mp3/ folder:
 *   0001.mp3 - 0099.mp3 (token number announcements)
 *   0100.mp3 (emergency announcement)
 */

// ============== WiFi & Firebase Credentials ==============
#define WIFI_SSID       "YOUR_WIFI_SSID"
#define WIFI_PASSWORD   "YOUR_WIFI_PASSWORD"

#define FIREBASE_HOST   "mediqueue-d1237-default-rtdb.firebaseio.com"
#define FIREBASE_API_KEY "AIzaSyBe9e_Vx5BvlLDXlbkZOhm4JQQ4pfH06Cg"

// ============== Pin Configuration ==============
#define BTN_NEXT        25
#define BTN_SKIP        26
#define BTN_EMERGENCY   27

// LCD I2C (default ESP32 SDA=21, SCL=22)
#define LCD_ADDR        0x27
#define LCD_COLS        16
#define LCD_ROWS        2

// DFPlayer on Serial2 (ESP32 default: RX2=16, TX2=17)
#define DFPLAYER_RX     16
#define DFPLAYER_TX     17

// ============== Debounce ==============
#define DEBOUNCE_MS     300

// ============== Includes ==============
#include <WiFi.h>
#include <Firebase_ESP_Client.h>
#include <addons/RTDBHelper.h>
#include <Wire.h>
#include <LiquidCrystal_I2C.h>
#include <DFRobotDFPlayerMini.h>

// ============== Objects ==============
FirebaseData fbdo;
FirebaseData fbdoStream;
FirebaseAuth auth;
FirebaseConfig config;

LiquidCrystal_I2C lcd(LCD_ADDR, LCD_COLS, LCD_ROWS);
DFRobotDFPlayerMini dfPlayer;

// ============== State Variables ==============
struct WaitingInfo {
  String keys[50];
  int tokens[50];
  int count;
};

WaitingInfo currentWaiting;

int currentToken = 0;
bool emergencyActive = false;
String currentDate = "";

unsigned long lastBtnNext = 0;
unsigned long lastBtnSkip = 0;
unsigned long lastBtnEmergency = 0;

bool firebaseReady = false;

// ============== Helper: Get today's date as YYYY-MM-DD ==============
String getTodayDate() {
  struct tm timeinfo;
  // Wait up to 10 seconds for time to sync via NTP
  if (getLocalTime(&timeinfo, 10000)) {
    // Check if it's actually synced (not default 1970-01-01)
    if (timeinfo.tm_year + 1900 > 2023) {
      char buf[11];
      sprintf(buf, "%04d-%02d-%02d", timeinfo.tm_year + 1900, timeinfo.tm_mon + 1, timeinfo.tm_mday);
      return String(buf);
    }
  }
  return "2026-04-18"; // fallback (set to today's date)
}

// ============== LCD Helpers ==============
void lcdShowToken(int token) {
  lcd.clear();
  lcd.setCursor(0, 0);
  lcd.print("  Now Serving:  ");
  lcd.setCursor(0, 1);
  lcd.print("   Token #");
  if (token < 10) lcd.print("0");
  lcd.print(token);
  lcd.print("     ");
}

void lcdShowEmergency() {
  lcd.clear();
  lcd.setCursor(0, 0);
  lcd.print(" Queue Delayed  ");
  lcd.setCursor(0, 1);
  lcd.print(" Due to Emergency");
}

void lcdShowMessage(String line1, String line2) {
  lcd.clear();
  lcd.setCursor(0, 0);
  lcd.print(line1);
  lcd.setCursor(0, 1);
  lcd.print(line2);
}

// ============== DFPlayer: Play token number ==============
void playTokenAudio(int token) {
  if (token > 0 && token <= 99) {
    dfPlayer.playMp3Folder(token); // plays /mp3/0001.mp3 - /mp3/0099.mp3
  }
}

void playEmergencyAudio() {
  dfPlayer.playMp3Folder(100); // plays /mp3/0100.mp3
}

// ============== WiFi Setup ==============
void connectWiFi() {
  lcd.clear();
  lcd.setCursor(0, 0);
  lcd.print("Connecting WiFi");
  lcd.setCursor(0, 1);
  lcd.print(WIFI_SSID);

  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.print("Connecting to WiFi");
  
  int attempts = 0;
  while (WiFi.status() != WL_CONNECTED && attempts < 30) {
    delay(500);
    Serial.print(".");
    attempts++;
  }

  if (WiFi.status() == WL_CONNECTED) {
    Serial.println("\nWiFi connected!");
    Serial.println(WiFi.localIP());
    lcdShowMessage("WiFi Connected!", WiFi.localIP().toString());
  } else {
    Serial.println("\nWiFi FAILED!");
    lcdShowMessage("WiFi FAILED!", "Check credentials");
  }
  delay(1500);
}

// ============== Firebase Setup ==============
void connectFirebase() {
  lcdShowMessage("Connecting to", "Firebase...");

  config.api_key = FIREBASE_API_KEY;
  config.database_url = String(FIREBASE_HOST);

  // Anonymous sign-in (test mode allows completely unauthenticated access
  // if Database Rules are set to ".read": true, ".write": true)
  config.signer.test_mode = true;

  // IMPORTANT: Increase response size buffer to hold the large JSON lists
  fbdo.setResponseSize(8192);

  Firebase.begin(&config, &auth);
  Firebase.reconnectWiFi(true);

  // Wait for Firebase to be ready
  unsigned long timeout = millis() + 10000;
  while (!Firebase.ready() && millis() < timeout) {
    delay(100);
  }

  if (Firebase.ready()) {
    firebaseReady = true;
    Serial.println("Firebase connected!");
    lcdShowMessage("Firebase Ready!", "");
  } else {
    Serial.println("Firebase FAILED!");
    lcdShowMessage("Firebase FAIL!", "Check config");
  }
  delay(1000);
}

// ============== Firebase: Read appointments for today ==============
// Fills the global currentWaiting struct with waiting appointments
void fetchWaitingAppointments() {
  currentWaiting.count = 0;

  if (!firebaseReady) {
    lcdShowMessage("Error:", "Not Ready");
    delay(1500);
    return;
  }

  String apptPath = "/appointments/" + currentDate;
  Serial.print("Fetching: ");
  Serial.println(apptPath);

  if (Firebase.RTDB.getJSON(&fbdo, apptPath)) {
    FirebaseJson *json = fbdo.to<FirebaseJson *>();
    if (json != nullptr) {
      size_t len = json->iteratorBegin();
      String key, value;
      int type;
      
      for (size_t i = 0; i < len; i++) {
        json->iteratorGet(i, type, key, value);
        
        // We just blindly test parsing rather than relying on type exactly
        FirebaseJson apptJson;
        apptJson.setJsonData(value);
        
        FirebaseJsonData statusData;
        FirebaseJsonData tokenData;
        
        apptJson.get(statusData, "status");
        apptJson.get(tokenData, "tokenNumber");
        
        if (statusData.success && statusData.stringValue == "waiting") {
          if (currentWaiting.count < 50) {
            currentWaiting.keys[currentWaiting.count] = key;
            currentWaiting.tokens[currentWaiting.count] = tokenData.intValue;
            currentWaiting.count++;
          }
        }
      }
      json->iteratorEnd();
      
      // Sort by token number
      for (int i = 0; i < currentWaiting.count - 1; i++) {
        for (int j = 0; j < currentWaiting.count - i - 1; j++) {
          if (currentWaiting.tokens[j] > currentWaiting.tokens[j + 1]) {
            int tmpToken = currentWaiting.tokens[j];
            currentWaiting.tokens[j] = currentWaiting.tokens[j + 1];
            currentWaiting.tokens[j + 1] = tmpToken;
            
            String tmpKey = currentWaiting.keys[j];
            currentWaiting.keys[j] = currentWaiting.keys[j + 1];
            currentWaiting.keys[j + 1] = tmpKey;
          }
        }
      }
    } else {
      lcdShowMessage("Parse Err", "JSON Null");
      delay(1500);
    }
  } else {
    Serial.println(fbdo.errorReason());
    String err = fbdo.errorReason();
    if (err.indexOf("Permission") >= 0) {
      lcdShowMessage("DB Error:", "Rules Denied");
    } else if (err.length() > 0) {
      lcdShowMessage("DB Error:", err.substring(0, 16));
    } else {
      lcdShowMessage("DB Error:", "Unknown / Check");
    }
    delay(2000);
  }
}

// ============== Button Handlers ==============

void handleNext() {
  Serial.println(">> NEXT pressed");
  lcdShowMessage("Processing...", "Next token...");

  fetchWaitingAppointments();

  if (currentWaiting.count == 0) {
    lcdShowMessage("Queue Empty!", "No more tokens");
    delay(2000);
    lcdShowToken(0);
    return;
  }

  // Mark first waiting as completed
  String path = "/appointments/" + currentDate + "/" + currentWaiting.keys[0] + "/status";
  Firebase.RTDB.setString(&fbdo, path, "completed");

  // Find next token
  int nextToken = 0;
  if (currentWaiting.count > 1) {
    nextToken = currentWaiting.tokens[1];
  }

  // Update console node
  FirebaseJson consoleUpdate;
  consoleUpdate.set("currentToken", nextToken);
  consoleUpdate.set("currentDate", currentDate);
  consoleUpdate.set("lastAction", "next");
  consoleUpdate.set("lastUpdated/.sv", "timestamp");
  Firebase.RTDB.updateNode(&fbdo, "/console", &consoleUpdate);

  currentToken = nextToken;

  if (nextToken > 0) {
    lcdShowToken(nextToken);
    playTokenAudio(nextToken);
  } else {
    lcdShowMessage("Queue Complete!", "All tokens done");
  }

  Serial.println("Next token: " + String(nextToken));
}

void handleSkip() {
  Serial.println(">> SKIP pressed");
  lcdShowMessage("Processing...", "Skipping token..");

  fetchWaitingAppointments();

  if (currentWaiting.count <= 1) {
    lcdShowMessage("Cannot Skip!", "Not enough tokens");
    delay(2000);
    if (currentToken > 0) lcdShowToken(currentToken);
    return;
  }

  // Current token to skip
  String currentKey = currentWaiting.keys[0];
  int currentTokenNum = currentWaiting.tokens[0];

  // Determine new position: 5 positions later
  int insertAfterIdx = (5 < currentWaiting.count) ? 5 : currentWaiting.count - 1;
  int newTokenNumber;

  if (insertAfterIdx >= currentWaiting.count - 1) {
    newTokenNumber = currentWaiting.tokens[currentWaiting.count - 1] + 1;
  } else {
    newTokenNumber = currentWaiting.tokens[insertAfterIdx] + 1;
  }

  // Read the full appointment data before deleting
  FirebaseJson apptData;
  String readPath = "/appointments/" + currentDate + "/" + currentKey;
  
  String patientId = "";
  String patientName = "";
  String timeSlot = "";
  
  if (Firebase.RTDB.getJSON(&fbdo, readPath)) {
    FirebaseJson *json = fbdo.to<FirebaseJson *>();
    if (json != nullptr) {
      FirebaseJsonData data;
      
      json->get(data, "patientId");
      if (data.success) patientId = data.stringValue;
      
      json->get(data, "patientName");
      if (data.success) patientName = data.stringValue;
      
      json->get(data, "timeSlot");
      if (data.success) timeSlot = data.stringValue;
    }
  }

  // Delete old entry
  Firebase.RTDB.deleteNode(&fbdo, readPath);

  // Create new entry with shifted position
  char tokenKeyBuf[15];
  sprintf(tokenKeyBuf, "token_%03d", newTokenNumber);
  String newTokenKey = String(tokenKeyBuf);
  String newPath = "/appointments/" + currentDate + "/" + newTokenKey;

  FirebaseJson newAppt;
  newAppt.set("patientId", patientId);
  newAppt.set("patientName", patientName);
  newAppt.set("date", currentDate);
  newAppt.set("timeSlot", timeSlot);
  newAppt.set("tokenNumber", newTokenNumber);
  newAppt.set("status", "waiting");
  Firebase.RTDB.setJSON(&fbdo, newPath, &newAppt);

  // New current is the next waiting (was index 1)
  int newCurrent = currentWaiting.tokens[1];

  // Update console
  FirebaseJson consoleUpdate;
  consoleUpdate.set("currentToken", newCurrent);
  consoleUpdate.set("currentDate", currentDate);
  consoleUpdate.set("lastAction", "skip");
  consoleUpdate.set("lastUpdated/.sv", "timestamp");
  Firebase.RTDB.updateNode(&fbdo, "/console", &consoleUpdate);

  currentToken = newCurrent;
  lcdShowToken(newCurrent);
  playTokenAudio(newCurrent);

  Serial.println("Skipped. New current: " + String(newCurrent));
}

void handleEmergency() {
  Serial.println(">> EMERGENCY pressed");

  emergencyActive = !emergencyActive;

  // Update Firebase
  FirebaseJson consoleUpdate;
  consoleUpdate.set("emergencyActive", emergencyActive);
  consoleUpdate.set("lastAction", emergencyActive ? "emergency_on" : "emergency_off");
  consoleUpdate.set("lastUpdated/.sv", "timestamp");
  Firebase.RTDB.updateNode(&fbdo, "/console", &consoleUpdate);

  if (emergencyActive) {
    lcdShowEmergency();
    playEmergencyAudio();
    Serial.println("Emergency ON");
  } else {
    // Restore current token display
    if (currentToken > 0) {
      lcdShowToken(currentToken);
      playTokenAudio(currentToken);
    } else {
      lcdShowMessage("Queue Ready", "Press NEXT");
    }
    Serial.println("Emergency OFF");
  }
}

// ============== SETUP ==============
void setup() {
  Serial.begin(115200);
  Serial.println("\n=== MediQueue Hardware Console ===");

  // Initialize LCD
  Wire.begin();
  lcd.init();
  lcd.backlight();
  lcdShowMessage("MediQueue", "Starting...");
  delay(1000);

  // Initialize buttons
  pinMode(BTN_NEXT, INPUT_PULLUP);
  pinMode(BTN_SKIP, INPUT_PULLUP);
  pinMode(BTN_EMERGENCY, INPUT_PULLUP);

  // Initialize DFPlayer
  Serial2.begin(9600, SERIAL_8N1, DFPLAYER_RX, DFPLAYER_TX);
  delay(500);
  
  if (dfPlayer.begin(Serial2)) {
    Serial.println("DFPlayer initialized.");
    dfPlayer.volume(25); // Volume: 0-30
  } else {
    Serial.println("DFPlayer init FAILED! Check wiring.");
    lcdShowMessage("DFPlayer ERROR!", "Check wiring");
    delay(2000);
  }

  // Connect WiFi
  connectWiFi();

  // Set time via NTP (needed for date)
  configTime(19800, 0, "pool.ntp.org", "time.nist.gov"); // IST = UTC+5:30 = 19800 seconds
  delay(2000);

  currentDate = getTodayDate();
  Serial.println("Current date: " + currentDate);

  // Connect Firebase
  connectFirebase();

  // Read initial console state from Firebase
  if (firebaseReady) {
    if (Firebase.RTDB.getJSON(&fbdo, "/console")) {
      FirebaseJson *json = fbdo.to<FirebaseJson *>();
      if (json != nullptr) {
        FirebaseJsonData data;

        json->get(data, "currentToken");
        if (data.success) currentToken = data.intValue;

        json->get(data, "emergencyActive");
        if (data.success) emergencyActive = data.boolValue;

        json->get(data, "currentDate");
        if (data.success && data.stringValue != "null" && data.stringValue.length() > 5) {
          currentDate = data.stringValue;
        }
      }
    }
  }

  // Show initial state
  if (emergencyActive) {
    lcdShowEmergency();
  } else if (currentToken > 0) {
    lcdShowToken(currentToken);
  } else {
    lcdShowMessage("MediQueue Ready", "Press NEXT");
  }

  Serial.println("Setup complete. Ready for input.");
}

// ============== LOOP ==============
void loop() {
  // Keep Firebase alive
  if (Firebase.ready()) {
    // Check buttons (active LOW with INPUT_PULLUP)
    unsigned long now = millis();

    // NEXT button
    if (digitalRead(BTN_NEXT) == LOW && (now - lastBtnNext > DEBOUNCE_MS)) {
      lastBtnNext = now;
      if (!emergencyActive) {
        handleNext();
      } else {
        lcdShowMessage("Emergency Active", "Disabled button");
        delay(1000);
        lcdShowEmergency();
      }
    }

    // SKIP button
    if (digitalRead(BTN_SKIP) == LOW && (now - lastBtnSkip > DEBOUNCE_MS)) {
      lastBtnSkip = now;
      if (!emergencyActive) {
        handleSkip();
      } else {
        lcdShowMessage("Emergency Active", "Disabled button");
        delay(1000);
        lcdShowEmergency();
      }
    }

    // EMERGENCY button
    if (digitalRead(BTN_EMERGENCY) == LOW && (now - lastBtnEmergency > DEBOUNCE_MS)) {
      lastBtnEmergency = now;
      handleEmergency();
    }
  }

  delay(50); // Small delay to prevent tight looping
}
