import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

const kCrimson = Color(0xFFA51C1C);
const kCrimsonDark = Color(0xFF5E1212);
const kCream = Color(0xFFF6EDD9);
const kCreamLight = Color(0xFFFBF6E9);
const kInk = Color(0xFF2B2320);

final peso = NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 0);
final dateFmt = DateFormat('MMM d, yyyy');

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kCrimson, primary: kCrimson);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    fontFamily: 'Roboto',
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: kInk,
      titleTextStyle: TextStyle(fontSize: 24, fontWeight: FontWeight.w500, color: kInk),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withOpacity(0.6),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white.withOpacity(0.55),
      indicatorColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 12,
            color: s.contains(WidgetState.selected) ? kCrimson : Colors.black54,
          )),
      iconTheme: WidgetStateProperty.resolveWith((s) =>
          IconThemeData(color: s.contains(WidgetState.selected) ? kCrimson : Colors.black54)),
    ),
  );
}
