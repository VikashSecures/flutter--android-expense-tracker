# 💰 Flutter Android Expense Tracker

A Flutter-based expense tracker app tailored for Android, featuring Firebase integration, custom monthly cycles, charts, group expense sharing, and modern UI. Built for real-time expense tracking with family or group collaboration.

---

## 🚀 Features

- 🔐 Firebase Authentication (Email/Password)
- 🧾 Add/Edit/Delete Expenses
- 📊 View Expenses by Category or Date
- 📈 Pie Charts and Month Comparison
- 👨‍👩‍👧‍👦 Group Expense Splitting & Admin Controls
- 🔄 Switch Between Multiple Groups
- 📅 Custom Monthly Cycle Start Day (Admin Only)

---

## 🔥 Firebase Setup

This app uses Firebase for auth and Firestore for storage.

To run it:

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Create a new Firebase project
3. Add an **Android app** (package name like `com.example.expensetracker`)
4. Download the `google-services.json` file
5. Place it in:

```
android/app/google-services.json
```

> ⚠️ This file is **not included in version control** for security. You must generate your own.

---

## 🛠 Getting Started

```bash
flutter pub get
flutter run
```

---

## 📦 Tech Stack

- Flutter 3.x
- Firebase Auth & Firestore
- Provider / Riverpod (if using state management)
- Charts package (e.g., fl_chart)
- Android SDK

---

## 👨‍💻 Contributing

Feel free to fork the project and submit a pull request if you'd like to contribute!

---

## 📄 License

MIT License © 2025 Vikash Chauhan
