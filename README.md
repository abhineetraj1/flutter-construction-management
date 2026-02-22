# Construction Manager

A modern, intelligent Flutter application designed to streamline construction project management. It empowers contractors and project managers to track budgets, expenses, and inventory in real-time, enhanced by on-device AI for predictive insights.

## Problem Statement

Managing construction projects is complex. Managers often face:
*   **Budget Overruns:** Lack of real-time visibility into spending rates leads to exhausted funds before project completion.
*   **Material Shortages:** Poor inventory tracking causes unexpected work stoppages when materials run out.
*   **Data Entry Fatigue:** Manually logging hundreds of receipts is time-consuming and prone to human error.
*   **Fraud & Errors:** Anomalous high-value transactions often go unnoticed in long lists of expenses.

## Features & Solutions

### 1. Smart Project Dashboard
*   **Feature:** Create and manage multiple projects with defined budgets. Visual indicators show real-time financial health (Green/Red status).
*   **Solves:** Provides an instant, high-level view of which projects are at risk, allowing for immediate corrective action.

### 2. AI-Powered Expense Tracking
*   **Feature:**
    *   **Receipt OCR:** Uses Google ML Kit to scan physical receipts via the camera, automatically extracting the description and total amount.
    *   **Anomaly Detection:** Automatically flags transactions that are significantly higher (3x) than the average cost for similar items.
*   **Solves:** Eliminates manual data entry errors and helps detect potential fraud or billing mistakes instantly.

### 3. Predictive Budget Analytics
*   **Feature:** Calculates the daily "burn rate" and predicts exactly how many days remain until the budget is depleted based on current spending habits.
*   **Solves:** Moves management from reactive to proactive, preventing budget exhaustion surprises.

### 4. Inventory Management
*   **Feature:** Track material purchases (batches, costs) and log consumption. The app calculates current stock levels in real-time.
*   **Solves:** Prevents work delays by ensuring managers know exactly what materials are on hand and when to reorder.

### 5. Secure & Offline-First
*   **Feature:** All data, including user credentials and financial records, is encrypted and stored locally using `flutter_secure_storage`.
*   **Solves:** Ensures data privacy and allows the app to function fully on remote construction sites without internet access.

##  Efficiency & Performance

*   **Automated Workflows:** By integrating OCR, the time required to log expenses is reduced from minutes to seconds.
*   **On-Device Processing:** All AI and ML features (OCR, Forecasting, Anomaly Detection) run locally on the device. This ensures zero latency, no cloud costs, and complete data privacy.
*   **Modern UI/UX:** Built with a clean Indigo & Amber theme using Material 3, ensuring the app is intuitive and easy to navigate even for non-technical users on site.

##  Tech Stack

*   **Framework:** Flutter (Dart)
*   **State Management:** Provider
*   **Local Storage:** Flutter Secure Storage
*   **AI/ML:** Google ML Kit (Text Recognition), Custom Dart Analytics
*   **UI:** Material Design 3

## Getting Started

1.  **Install Dependencies:**
    ```bash
    flutter pub get
    ```

2.  **Run the App:**
    ```bash
    flutter run
    ```

3.  **First Use:**
    *   Register a local account.
    *   Create a project.
    *   Start scanning receipts or adding inventory!


# Languages and Tools:

<p align="left"> <a href="https://dart.dev" target="_blank" rel="noreferrer"> <img src="https://www.vectorlogo.zone/logos/dartlang/dartlang-icon.svg" alt="dart" width="40" height="40"/> </a> <a href="https://flutter.dev" target="_blank" rel="noreferrer"> <img src="https://www.vectorlogo.zone/logos/flutterio/flutterio-icon.svg" alt="flutter" width="40" height="40"/> </a> </p>

# Developer
*   [Abhineet Raj](https://github.com/abhineetraj1)