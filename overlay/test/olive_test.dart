import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:job_finder_app/brand.dart';
import 'package:job_finder_app/main.dart';
import 'package:job_finder_app/sathi.dart';
import 'package:job_finder_app/job_data.dart';
import 'package:job_finder_app/career_profile.dart';
import 'package:job_finder_app/notice_parser.dart';
import 'package:job_finder_app/olive_match.dart';
import 'package:job_finder_app/portfolio.dart';
import 'package:job_finder_app/onboardingScreen/onboarding_screen.dart';
import 'package:job_finder_app/onboardingScreen/widgets/display_pictures.dart';
void main() {
 test('Olive Match does not assume an age cutoff or unknown qualifications',(){
   final result=compareVacancy({'Date of birth':'2006-12-14','Qualification':'BCA','Skills':'Java, JavaScript'}, {'Age requirement':'18–25 years'}, summary:'JavaScript developer', government:true);
   expect(result[0].state,MatchState.review);
   expect(result[1].state,MatchState.missing);
   expect(result[3].evidence,'JavaScript');
 });
 test('Olive Match evaluates an explicit date, flags exceptions, and rejects invalid dates',(){
   List<MatchCheck> match(String dob,String rule)=>compareVacancy({'Date of birth':dob},{'Age requirement':rule},summary:'',government:true);
   expect(match('2006-12-14','18–25 years as on 2024-12-13')[0].state,MatchState.review);
   expect(match('2006-12-14','18–25 years as on 2024-12-14')[0].state,MatchState.aligned);
   expect(match('2006-12-14','18–25 years as on 2024-12-14 SC relaxation')[0].state,MatchState.review);
   expect(match('2006-02-30','18–25 years as on 2024-12-14')[0].state,MatchState.missing);
 });
 test('invalid RSS is not mistaken for a successfully empty source',(){
   expect(()=>parseFeed('Source','<error>Unavailable</error>'),throwsFormatException);
   expect(parseFeed('Source','<rss><channel></channel></rss>'),isEmpty);
 });
 test('ambiguous age and experience do not silently hide listings',(){
   expect(matchesPreferences({'Date of birth':'2006-12-14','Career stage':'Student'},sector:'Government',title:'Assistant',category:'Other jobs',location:'',salary:'',employment:'',workplace:'',ageRequirement:'25–30 years',experienceRequirement:'minimum 2 years'),true);
 });
 test('resume extraction does not invent unavailable details',(){
   final p=extractResume('Ansh Singh\nansh@example.com\nEducation\nBCA Data Science\nSkills: Python, SQL\nProjects\nPortfolio');
   expect(p['Full name'],'Ansh Singh');expect(p['Email'],'ansh@example.com');expect(p['Qualification'],'BCA Data Science');expect(p['Skills'],'Python, SQL');expect(p.containsKey('Date of birth'),false);
 });
 test('developer resume layout keeps section labels, grades, project dates and link annotations',(){
   final p=extractResume('''EXAMPLE PERSON
Developer
Example City, Punjab (123456) | +91-9000000000 | person@example.com | Social label
CAREER OBJECTIVE
Seeking a web developer role.
KEY COMPETENCIES
•
Technical Skills: HTML, CSS, JavaScript
•
Interpersonal Skills: Problem-Solving
EDUCATION
Bachelor of Computer Applications
Example University, Example City, Punjab | 2028 CGPA: 8.0
Senior Secondary | 2024 Percentage: 80%
Secondary | 2022 Percentage: 90%
PROJECTS
•
Example Clipboard: File Sharing Platform
2026
Role: Developed a sharing tool.
Achievement: Added retrieval and storage.
•
Example Dashboard: Analytics
2026
Role: Developed a dashboard.
Achievement: Added metrics.
•
Example Website (SQL)
2025
Role: Built a website.
CERTIFICATIONS
•
Example Course
2025
•
Another Course
2025
INTERESTS & HOBBIES
•
Web Development''',embeddedLinks:['https://github.com/example-user','https://example.org/profile','mailto:person@example.com']);
   expect(p['Full name'],'EXAMPLE PERSON');
   expect(p['Professional title'],'Developer');
   expect(p['District'],'Example City');expect(p['State'],'Punjab');expect(p['Phone'],'+91-9000000000');
   expect(p['Qualification'],contains('CGPA: 8.0'));expect(p['Qualification'],contains('Percentage: 90%'));
   expect(p['University / School'],'Example University, Example City, Punjab');expect(p['Graduation year'],'2028');
   expect(p['Skills'],contains('Technical Skills: HTML'));expect(p['Skills'],contains('Interpersonal Skills'));
   expect(p['Summary'],'Seeking a web developer role.');
   expect(p['Certifications']!.split('\n').where((v)=>v=='2025').length,2);
   expect(p['Interests'],contains('Web Development'));expect(p['Professional links'],contains('https://github.com/example-user'));expect(p['Professional links'],isNot(contains('mailto:')));
   final projects=resumeProjectEntries(p['Projects']!);
   expect(projects.length,3);expect(projects.map((x)=>x['date']).toList(),['2026','2026','2025']);expect(projects.first['title'],'Example Clipboard');expect(projects.first['description'],contains('Achievement: Added retrieval'));
   expect(p.containsKey('Category'),false);
 });
 test('creative resume layout recognizes work samples, mixed certifications and interests',(){
   final p=extractResume('''EXAMPLE PERSON
Video Editor & Graphic Designer
Example City, Punjab (123456) | person@example.com
CAREER OBJECTIVE
Creative editor with hands-on practice.
KEY COMPETENCIES
• Video Editing: Reels, Audio Sync,
Basic Color Correction
• Software: Editing Suite (Intermediate)
EDUCATION
Bachelor Degree
Example University | 2028
CREATIVE EXPERIENCE
Independent Creative Practice 2019 - Present
• Personal and freelance work.
SELECTED CREATIVE WORK
• Music Video: Edited a song,
synchronizing lyrics and timing.
• Social Creatives: Designed posters.
• Short-Form Reels: Created videos.
RELEVANT CERTIFICATION & INTERESTS
• Example Creative Course - 2024
• Video Editing, Graphic Design, Visual Storytelling''',embeddedLinks:['https://example.com/editor']);
   expect(p['Professional title'],'Video Editor & Graphic Designer');
   expect(p['Skills'],contains('Basic Color Correction'));
   expect(p['Experience'],contains('2019 - Present'));
   expect(p['Experience'],isNot(contains('Music Video')));
   expect(p['Certifications'],contains('Example Creative Course - 2024'));
   expect(p['Interests'],contains('Visual Storytelling'));
   expect(p['Professional links'],contains('https://example.com/editor'));
   final projects=resumeProjectEntries(p['Projects']!);
   expect(projects.length,3);
   expect(projects.first['title'],'Music Video');expect(projects.first['description'],contains('synchronizing lyrics and timing'));
 });
 test('welcome employers come only from the retrieved listings, not mock vacancy counts',(){
   final a=Vacancy('SSC Assistant','https://example.org/a','Fixture','','',employer:'SSC');
   final b=Vacancy('SSC Officer','https://example.org/b','Fixture','','',employer:'SSC');
   final c=Vacancy('Engineer','https://example.org/c','Fixture','','',sector:'Private',employer:'Example Company');
   final d=Vacancy('SSC Admit Card','https://example.org/d','Fixture','','',employer:'SSC');
   final entries=welcomeEmployers([a,b,c,d]);
   expect(entries.length,2);expect(entries.first.name,'SSC');expect(entries.first.count,2);expect(entries.last.name,'Example Company');expect(entries.last.count,1);
   expect(welcomeEmployers([]),isEmpty);expect(welcomeSources().every((e)=>e.count==null&&Uri.parse(e.url).scheme=='https'),true);
 });
 testWidgets('welcome screen fits a compact device in both themes and starts setup', (tester) async {
   tester.view.physicalSize=const Size(320,640);tester.view.devicePixelRatio=1;
   addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
   store.latestFetchedJobs=[];store.loading=false;store.profile={};
   for(final brightness in [Brightness.light,Brightness.dark]){
     await tester.pumpWidget(MaterialApp(key:ValueKey(brightness),theme:oliveTheme(brightness,useGoogleFonts:false),home:const OnboardingScreen(fetchOnStart:false)));
     await tester.pumpAndSettle();
     expect(find.text('SOURCE DIRECTORY'),findsOneWidget);
     expect(find.text('No live listings loaded yet. Browse official sources instead.'),findsOneWidget);
     expect(tester.takeException(),isNull);
     await tester.ensureVisible(find.text('Set up my career space'));await tester.tap(find.text('Set up my career space'));await tester.pumpAndSettle();
     expect(find.text('Already have a resume?'),findsOneWidget);
   }
 });
 testWidgets('welcome source tile opens the real recruitment portal', (tester) async {
   const channel=MethodChannel('jobsathi/native');String opened='';
   TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call)async{if(call.method=='open')opened=call.arguments as String;return null;});
   await tester.pumpWidget(MaterialApp(theme:oliveTheme(Brightness.light,useGoogleFonts:false),home:Scaffold(body:SingleChildScrollView(child:DisplayPictures(size:const Size(400,800),dpAnimation:const AlwaysStoppedAnimation(1.0))))));
   await tester.pumpAndSettle();
   await tester.tap(find.text('SSC'));await tester.pumpAndSettle();
   expect(opened,portals['SSC']);
   TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,null);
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
 test('resume import preserves distinct multiline sections and professional links',(){
   final p=extractResume('ANSH SINGH\nWeb Developer\nansh@example.com | +91 98765 43210\nPROFESSIONAL SUMMARY\nBuilding accessible applications.\nEDUCATION\nBachelor of Computer Applications\nExample University\n2024 – 2027\nTECHNICAL SKILLS\nDart, Flutter, Python\nSELECTED PROJECTS\nOlive — Job search app\nhttps://github.com/example/olive\nAWARDS & ACHIEVEMENTS\nBest project award\nLANGUAGES\nEnglish, Punjabi\nREFERENCES\nAvailable on request\nhttps://example.vercel.app');
   expect(p['Full name'],'ANSH SINGH');expect(p['Email'],'ansh@example.com');expect(p['Phone'],'+91 98765 43210');
   expect(p['University / School'],'Example University');expect(p['Graduation year'],'2027');
   expect(p['Skills'],'Dart, Flutter, Python');expect(p['Projects'],contains('Olive'));expect(p['Achievements'],'Best project award');expect(p['Languages'],'English, Punjabi');
   expect(p['Professional links'],contains('https://github.com/example/olive'));expect(p['Professional links'],contains('https://example.vercel.app'));expect(p.containsKey('Category'),false);
 });
 test('recruitment table preserves category fee, bond and salary',(){
   final r=extractRequirements('<article><h2>Application Fee</h2><table><tr><td>General / OBC</td><td>₹500</td></tr><tr><td>SC / ST / PwBD</td><td>Nil</td></tr></table><h2>Salary</h2><p>₹35,400 per month</p><table><tr><td>Service Bond</td><td>2 years</td></tr><tr><td>Age Limit</td><td>18–27 years</td></tr></table><p>SC/ST: 5 years relaxation</p><h2>Important Links</h2></article>');
   expect(r['Application fee'],contains('General / OBC: ₹500'));expect(r['SC application fee'],'SC / ST / PwBD: Nil');
   expect(r['Salary'],'₹35,400 per month');expect(r['Service bond'],'2 years');expect(r['SC age relaxation'],'SC/ST: 5 years relaxation');
 });
 test('direct application excludes aggregators, PDFs, root sites and redirect tricks',(){
   final x=extractNoticeLinks('<article><table><tr><td>Apply Online</td><td><a href="https://ssc.gov.in/portal/application/123">Click Here</a></td></tr><tr><td>Apply Online</td><td><a href="https://www.freejobalert.com/apply/123">Click Here</a></td></tr><tr><td>Apply Online</td><td><a href="https://ssc.gov.in/">Click Here</a></td></tr><tr><td>Apply Now</td><td><a href="https://ssc.gov.in/redirect?url=https://freejobalert.com/">Click here</a></td></tr><tr><td>Official Notification</td><td><a href="https://ssc.gov.in/notice.pdf">Download</a></td></tr></table></article>','https://freejobalert.com/example',government:true,employerDomain:'ssc.gov.in');
   expect(x.applications,['https://ssc.gov.in/portal/application/123']);expect(x.officialNotices,['https://ssc.gov.in/notice.pdf']);
   expect(isDirectApplication('https://jobs.lever.co/cred/123/apply',government:false,employerDomain:'cred.club'),true);
   expect(isDirectApplication('https://ssc.gov.in.evil.example/apply',government:true,employerDomain:'ssc.gov.in'),false);
 });
 test('portfolio entries remain separate from private profile and update resume content',(){
   final p=<String,dynamic>{'Full name':'Example Person','Email':'private@example.com','Category':'SC','Projects':'Imported project','Portfolio items':[const PortfolioItem(id:'1',kind:'Project',title:'New app',description:'Built in Flutter').toJson(),const PortfolioItem(id:'2',kind:'Achievement',title:'Hackathon winner').toJson()]};
   expect(portfolioItems(p).length,2);expect(portfolioShareText(p),contains('New app'));expect(portfolioShareText(p),isNot(contains('private@example.com')));expect(portfolioShareText(p),isNot(contains('SC')));
   expect(profileForResume(p)['Projects'],contains('Imported project'));expect(profileForResume(p)['Projects'],contains('New app'));expect(profileForResume(p)['Achievements'],contains('Hackathon winner'));
 });
 testWidgets('private Apply Now opens only the employer application URL', (tester) async {
  const channel=MethodChannel('jobsathi/native');String opened='';
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call) async {
    if(call.method=='open')opened=call.arguments as String;return null;
  });
  final job=Vacancy('Software Engineer','https://jobs.lever.co/cred/123','CRED careers','Salary: INR 40000 per month','',sector:'Private',employer:'CRED',applyUrl:'https://jobs.lever.co/cred/123/apply',domain:'');
  await tester.pumpWidget(MaterialApp(theme:oliveTheme(Brightness.light,useGoogleFonts:false),home:JobDetailsPage(job:job)));
  final button=find.text('Apply now • official portal');expect(button,findsOneWidget);await tester.tap(button);await tester.pumpAndSettle();expect(opened,'https://jobs.lever.co/cred/123/apply');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,null);
 });
 testWidgets('portfolio editor saves a structured achievement', (tester) async {
  PortfolioItem? item;
  await tester.pumpWidget(MaterialApp(theme:oliveTheme(Brightness.light,useGoogleFonts:false),home:Builder(builder:(c)=>Scaffold(body:TextButton(onPressed:()async{item=await Navigator.push<PortfolioItem>(c,MaterialPageRoute(builder:(_)=>const PortfolioEditor(kind:'Achievement')));},child:const Text('Add'))))));
  await tester.tap(find.text('Add'));await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).first,'Hackathon');
  await tester.ensureVisible(find.text('Save to portfolio'));await tester.tap(find.text('Save to portfolio'));await tester.pumpAndSettle();
  expect(item?.kind,'Achievement');expect(item?.title,'Hackathon');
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
 test('dark and light theme surfaces keep accessible semantic contrast',(){
  final light=oliveTheme(Brightness.light,useGoogleFonts:false);
  final dark=oliveTheme(Brightness.dark,useGoogleFonts:false);
  expect(light.brightness,Brightness.light);
  expect(dark.brightness,Brightness.dark);
  expect(light.colorScheme.surface.computeLuminance(),greaterThan(.9));
  expect(dark.colorScheme.surface.computeLuminance(),lessThan(.03));
  expect(dark.colorScheme.onPrimary.computeLuminance(),lessThan(.2));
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
