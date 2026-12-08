import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:job_finder_app/brand.dart';
import 'package:job_finder_app/main.dart';
import 'package:job_finder_app/sathi.dart';
import 'package:job_finder_app/job_data.dart';
import 'package:job_finder_app/career_profile.dart';
void main() {
 test('resume extraction does not invent unavailable details',(){
   final p=extractResume('Ansh Singh\nansh@example.com\nEducation\nBCA Data Science\nSkills: Python, SQL\nProjects\nPortfolio');
   expect(p['Full name'],'Ansh Singh');expect(p['Email'],'ansh@example.com');expect(p['Qualification'],'BCA Data Science');expect(p['Skills'],'Python, SQL');expect(p.containsKey('Date of birth'),false);
 });
 test('preferences reject unrelated sector and role and explicit low salary',(){
   final p={'Career sector':'Private','Preferred roles':'Office / IT','Minimum salary':'20000'};
   bool match(String sector,String title,String salary)=>matchesPreferences(p,sector:sector,title:title,category:'Private jobs',location:'India',salary:salary,employment:'Full time',workplace:'');
   expect(match('Government','Software Engineer',''),false);
   expect(match('Private','Nurse',''),false);
   expect(match('Private','Software Engineer','INR 10000–15000 per month'),false);
   expect(match('Private','Software Engineer','INR 30000 per month'),true);
   expect(match('Private','Software Engineer',''),true);
 });
 test('ATS checklist and keyword matching reflect supplied information',(){
   final a=assessResume({'Full name':'Ansh Singh','Email':'a@example.com','Skills':'Python, SQL'},'Python, Java');
   expect(a.matched,['python']);expect(a.missing,['java']);expect(a.score,greaterThan(0));expect(a.score,lessThan(100));
 });
 test('extracts exam date, bond, selection and fee from source',(){
   final r=extractRequirements('<p>Exam Date: 1 Jan 2027</p><p>Service Bond: 2 years</p><p>Selection process: Written test</p><p>Application fee: ₹500</p>');
   expect(r['Exam date'],'1 Jan 2027');expect(r['Service bond'],'2 years');expect(r['Selection process'],'Written test');expect(r['Application fee'],'₹500');
 });
 test('application display name is Olive only',(){expect(appName,'Olive');});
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
 test('company posting parser retains India jobs and explicit salary',(){
   final jobs=parseLever('CRED','[{"text":"Engineer","hostedUrl":"https://jobs.lever.co/cred/123","applyUrl":"https://jobs.lever.co/cred/123/apply","categories":{"location":"Bengaluru","commitment":"Full time"},"descriptionPlain":"Experience: 2 years","salaryRange":{"min":10000,"max":20000,"currency":"INR","interval":"per month"}},{"text":"Other","hostedUrl":"https://jobs.lever.co/cred/456","applyUrl":"https://jobs.lever.co/cred/456/apply","categories":{"location":"New York"}}]');
   expect(jobs.length,1);
   final job=Vacancy.from(jobs.first);
   expect(job.sector,'Private');
   expect(job.employer,'CRED');
   expect(job.salary,'INR 10000 – 20000 per month');
   expect(job.applyUrl,endsWith('/apply'));
   expect(Vacancy.from(job.toJson()).location,'Bengaluru');
 });
 test('published requirements extracted with no invented missing values',(){
  final fields=extractRequirements('<p>Age Limit: 18–27 years</p><p>Salary: ₹35,000 per month</p><p>Experience: 2 years</p><p>Qualification: Graduate</p>');
  expect(fields['Age requirement'],'18–27 years');
  expect(fields['Salary'],'₹35,000 per month');
  expect(fields['Experience'],'2 years');
  expect(fields['Qualification'],'Graduate');
  expect(fields.containsKey('Deadline'),false);
  expect(employerFor('SSC CGL Recruitment'),'SSC');
 });
 testWidgets('bottom navigation and drawer open the expected screens', (tester) async {
  store.ready=true;store.jobs=[];store.error='';
  await tester.pumpWidget(MaterialApp(theme:oliveTheme(Brightness.light,useGoogleFonts:false),home:const SathiHome()));
  expect(find.text('Home'),findsOneWidget);
  await tester.tap(find.text('Explore'));await tester.pumpAndSettle();
  expect(find.text('Explore jobs'),findsOneWidget);
  await tester.tap(find.text('Saved'));await tester.pumpAndSettle();
  expect(find.text('Saved jobs'),findsOneWidget);
  await tester.tap(find.byTooltip('Open menu'));await tester.pumpAndSettle();
  final menu=find.descendant(of:find.byType(Drawer),matching:find.byType(Scrollable));
  await tester.scrollUntilVisible(find.text('Resumes & documents'),150,scrollable:menu);
  expect(find.text('Resumes & documents'),findsOneWidget);
  await tester.scrollUntilVisible(find.text('Appearance'),150,scrollable:menu);
  await tester.tap(find.text('Appearance'));await tester.pumpAndSettle();
  expect(find.text('Choose your theme'),findsOneWidget);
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
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call) async {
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
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,null);
 });
 testWidgets('brand images are bundled', (tester) async {
  for(final name in ['olive_wordmark_black.png','olive_wordmark_white.png','olive_banner_mark.png','olive_icon.png']){
   final bytes=await rootBundle.load(brandAssets+name);
   expect(bytes.lengthInBytes,greaterThan(100));
  }
 });
}
