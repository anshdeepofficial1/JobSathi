import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:job_finder_app/brand.dart';
import 'package:job_finder_app/main.dart';
import 'package:job_finder_app/sathi.dart';
void main() {
 test('RSS parser reads source title link and description',(){
  final result=parseFeed('Fixture','<rss><channel><item><title>Railway Recruitment</title><link>https://example.org/notice</link><description><![CDATA[<p>Official details</p>]]></description><pubDate>Mon, 07 Dec 2026 10:00:00 GMT</pubDate></item><item><title>Invalid URL</title><link>javascript:bad</link></item></channel></rss>');
  expect(result.length,1);
  expect(result.first.title,'Railway Recruitment');
  expect(result.first.summary,'Official details');
  expect(result.first.type,'Railways');
 });
 test('classifies result and admit card separately',(){
  expect(category('SSC Admit Card'),'Admit cards');
  expect(category('Bank Recruitment Result'),'Results');
  expect(category('Computer Assistant Recruitment'),'Office / IT');
 });
 test('cache serialization preserves job metadata',(){
  final j=Vacancy('Title','https://example.org','Source','Summary','Date');
  final copy=Vacancy.from(j.toJson());
  expect(copy.toJson(),j.toJson());
 });
 test('appearance defaults to system and maps all options',(){
  expect(parseAppearance(null),ThemeMode.system);
  expect(parseAppearance('invalid'),ThemeMode.system);
  for(final mode in ThemeMode.values){expect(parseAppearance(appearanceName(mode)),mode);}
 });
 test('dark theme surfaces and text use coherent contrast',(){
  final light=oliveTheme(Brightness.light,useGoogleFonts:false);
  final dark=oliveTheme(Brightness.dark,useGoogleFonts:false);
  expect(light.colorScheme.surface,Colors.white);
  expect(dark.colorScheme.surface,const Color(0xFF222222));
  expect(dark.colorScheme.onPrimary,Colors.black);
  expect(dark.colorScheme.onSurface.computeLuminance(),greaterThan(0.7));
 });
 testWidgets('appearance controls switch and persist theme', (tester) async {
  const channel=MethodChannel('jobsathi/native');
  String saved='system';
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call) async {
   if(call.method=='themeSet'){saved=call.arguments as String;return null;}
   if(call.method=='themeGet')return saved;
   return null;
  });
  appearance.value=ThemeMode.system;
  await tester.pumpWidget(ValueListenableBuilder<ThemeMode>(valueListenable:appearance,builder:(_,mode,__)=>MaterialApp(theme:oliveTheme(Brightness.light,useGoogleFonts:false),darkTheme:oliveTheme(Brightness.dark,useGoogleFonts:false),themeMode:mode,home:const AppearancePage())));
  await tester.tap(find.text('Dark'));await tester.pumpAndSettle();
  expect(saved,'dark');
  expect(Theme.of(tester.element(find.text('Choose your theme'))).brightness,Brightness.dark);
  await tester.tap(find.text('Light'));await tester.pumpAndSettle();
  expect(saved,'light');
  expect(Theme.of(tester.element(find.text('Choose your theme'))).brightness,Brightness.light);
  await tester.tap(find.text('System (Auto)'));await tester.pumpAndSettle();
  expect(saved,'system');
  appearance.value=ThemeMode.dark;
  await restoreAppearance();await tester.pumpAndSettle();
  expect(appearance.value,ThemeMode.system);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,null);
 });
 testWidgets('brand images are bundled', (tester) async {
  for(final name in ['olive_wordmark_black.png','olive_wordmark_white.png','olive_banner_mark.png','olive_icon.png']){
   final bytes=await rootBundle.load(brandAssets+name);
   expect(bytes.lengthInBytes,greaterThan(100));
  }
 });
}
