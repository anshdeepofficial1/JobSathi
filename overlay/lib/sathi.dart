import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:xml/xml.dart';
import 'constants.dart';
import 'brand.dart';

const native = MethodChannel('jobsathi/native');
const sources = {
  'FreeJobAlert': 'https://www.freejobalert.com/feed/',
  'Indian Govt Jobs': 'https://www.indgovtjobs.in/feeds/posts/default?alt=rss'
};
const portals = {
  'SSC': 'https://ssc.gov.in/',
  'UPSC': 'https://upsc.gov.in/',
  'IBPS': 'https://www.ibps.in/',
  'Railways': 'https://www.rrbcdg.gov.in/',
  'Punjab PSSSB': 'https://sssb.punjab.gov.in/',
  'NCS': 'https://www.ncs.gov.in/'
};
String clean(String raw) => raw.replaceAll(RegExp(r'<[^>]+>'), ' ').replaceAll('&nbsp;', ' ').replaceAll('&amp;', '&').replaceAll('&quot;', '"').replaceAll('&#8211;', '–').replaceAll(RegExp(r'\s+'), ' ').trim();
String category(String title) {
  final s=title.toLowerCase();
  if(s.contains('admit card')) return 'Admit cards';
  if(s.contains('result') || s.contains('answer key')) return 'Results';
  if(s.contains('railway') || s.contains('rrb')) return 'Railways';
  if(s.contains('bank') || s.contains('ibps') || s.contains('sbi')) return 'Banking';
  if(s.contains('police') || s.contains('army') || s.contains('navy') || s.contains('defence')) return 'Defence';
  if(s.contains('teacher') || s.contains('faculty')) return 'Teaching';
  if(s.contains('computer') || s.contains('data entry') || s.contains(' clerk') || s.contains('assistant')) return 'Office / IT';
  return 'Other jobs';
}
class Vacancy {
  final String title, url, source, summary, date;
  Vacancy(this.title,this.url,this.source,this.summary,this.date);
  factory Vacancy.from(Map x)=>Vacancy(x['title']??'',x['url']??'',x['source']??'',x['summary']??'',x['date']??'');
  Map<String,String> toJson()=>{'title':title,'url':url,'source':source,'summary':summary,'date':date};
  String get type=>category(title);
  bool get isJob=>type!='Results' && type!='Admit cards';
}
Future<String> getText(String url) async {
  final client=HttpClient()..connectionTimeout=const Duration(seconds:12);
  try {
    final request=await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds:15));
    request.headers.set('User-Agent','Olive/1.0 RSS Reader');
    final response=await request.close().timeout(const Duration(seconds:20));
    if(response.statusCode!=200) throw HttpException('HTTP ${response.statusCode}');
    return await response.transform(utf8.decoder).join().timeout(const Duration(seconds:20));
  } finally {client.close(force:true);}
}
Future<List<Vacancy>> feed(String name,String url) async => parseFeed(name,await getText(url));
List<Vacancy> parseFeed(String name,String raw) {
  final doc=XmlDocument.parse(raw);
  final items=doc.findAllElements('item');
  String val(XmlElement e,String k)=>e.getElement(k)?.text??'';
  return items.map((e)=>Vacancy(clean(val(e,'title')),val(e,'link').trim(),name,clean(val(e,'description')),val(e,'pubDate'))).where((j)=>j.title.isNotEmpty && ['http','https'].contains(Uri.tryParse(j.url)?.scheme)).toList();
}
class SathiStore extends ChangeNotifier {
  Map<String,dynamic> profile={};
  List<Vacancy> jobs=[];
  Set<String> saved={};
  Map<String,String> applied={};
  List<String> alerts=[];
  List<String> documents=[];
  bool notifications=true, loading=false, ready=false;
  String error='';
  Future<void> load() async {
    try {
      final raw=await native.invokeMethod<String>('load');
      final m=jsonDecode(raw??'{}') as Map;
      profile=Map<String,dynamic>.from(m['profile']??{});
      jobs=(m['jobs'] as List? ?? []).map((x)=>Vacancy.from(x)).toList();
      saved=Set<String>.from(m['saved']??[]);
      applied=Map<String,String>.from(m['applied']??{});
      alerts=List<String>.from(m['alerts']??[]);
      documents=List<String>.from(m['documents']??[]);
      notifications=m['notifications']??true;
    } catch (_) {}
    try{final recent=await native.invokeMethod<List<dynamic>>('backgroundAlerts');if(recent!=null){for(final a in recent.reversed){if(!alerts.contains(a.toString()))alerts.insert(0,a.toString());}}}catch(_){} ready=true;notifyListeners();await persist();await refresh();
  }
  Future<void> persist() async {
    await native.invokeMethod('save',jsonEncode({'profile':profile,'jobs':jobs.map((j)=>j.toJson()).toList(),'saved':saved.toList(),'applied':applied,'alerts':alerts,'documents':documents,'notifications':notifications}));
  }
  Future<void> refresh() async {
    if(loading)return;
    loading=true;error='';notifyListeners();
    final previous=jobs.map((j)=>j.url).toSet();
    final fetched=await Future.wait(sources.entries.map((e) async {try{return await feed(e.key,e.value);}catch(_){return <Vacancy>[];}}));
    final fresh=<String,Vacancy>{};
    for(final list in fetched){for(final j in list){fresh[j.url]=j;}}
    if(fresh.isEmpty){error='Sources unavailable. Check your internet and refresh.';}
    else {
      final added=fresh.values.where((j)=>!previous.contains(j.url)&&j.isJob).toList();
      final healthy=fresh.values.map((j)=>j.source).toSet();for(final j in jobs){if(saved.contains(j.url)||applied.containsKey(j.url)||!healthy.contains(j.source))fresh.putIfAbsent(j.url,()=>j);}
      jobs=fresh.values.toList();
      if(previous.isNotEmpty&&added.isNotEmpty){
        alerts.insert(0,'${added.length} new vacancies • ${DateTime.now().toLocal().toString().substring(0,16)}');
        if(notifications) await native.invokeMethod('notify','${added.length} new vacancies available').catchError((_)=>null);
      }
      if(alerts.length>50)alerts=alerts.take(50).toList();
      await persist();
    }
    loading=false;notifyListeners();
  }
  void update(){notifyListeners();persist();}
}
final store=SathiStore();
Future<void> openLink(BuildContext context,String url) async {
  final uri=Uri.tryParse(url);
  if(uri==null||!['http','https'].contains(uri.scheme))return;
  try{await native.invokeMethod('open',url);}catch(_){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to open link')));}
}
void go(BuildContext c,Widget page)=>Navigator.push(c,MaterialPageRoute(builder:(_)=>page));
Widget action(String title,VoidCallback onTap)=>ElevatedButton(onPressed:onTap,style:ElevatedButton.styleFrom(primary:primaryColor,onPrimary:Colors.black,minimumSize:const Size(double.infinity,54),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24))),child:Text(title));
Widget section(String title,Widget child)=>Builder(builder:(context)=>Container(margin:const EdgeInsets.only(bottom:16),padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:oliveSurface(context),borderRadius:BorderRadius.circular(24),boxShadow:isDark(context)?const []:const [BoxShadow(color:Colors.black12,blurRadius:6)]),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(title,style:const TextStyle(fontSize:21,fontWeight:FontWeight.bold)),const SizedBox(height:12),child])));
class SathiHome extends StatefulWidget {const SathiHome({Key? key}):super(key:key);@override State<SathiHome> createState()=>_SathiHomeState();}
class _SathiHomeState extends State<SathiHome> with SingleTickerProviderStateMixin {
  late final AnimationController animation;
  @override void initState(){super.initState();animation=AnimationController(vsync:this,duration:const Duration(milliseconds:2000))..forward();if(!store.ready)store.load();}
  @override void dispose(){animation.dispose();super.dispose();}
  Widget slide(int i,Widget w)=>AnimatedBuilder(animation:animation,child:w,builder:(_,c)=>Transform.translate(offset:Offset(0,MediaQuery.of(context).size.height*(1-Curves.decelerate.transform(((animation.value-i*.1)/.7).clamp(0.0,1.0).toDouble()))),child:c));
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:store,builder:(context,_) {
    final jobs=store.jobs.where((j)=>j.isJob).toList();
    return Scaffold(drawer:Drawer(child:SafeArea(child:ListView(children:[
      const Padding(padding:EdgeInsets.fromLTRB(16,12,16,12),child:OliveBrandBanner()),
      for(final item in <List<dynamic>>[[Icons.search,'Explore jobs',const JobListPage()],[Icons.bookmark_outline,'Saved jobs',const JobListPage(savedOnly:true)],[Icons.assignment_outlined,'Applications',const ApplicationsPage()],[Icons.person_outline,'My profile',const ProfilePage()],[Icons.description_outlined,'Resumes & documents',const ResumePage()],[Icons.school_outlined,'Exam preparation',const PrepPage()],[Icons.notifications_none,'Notifications',const AlertPage()],[Icons.public,'Official portals',const PortalsPage()],[Icons.settings_brightness_outlined,'Appearance',const AppearancePage()]]) ListTile(leading:Icon(item[0]),title:Text(item[1]),onTap:(){Navigator.pop(context);go(context,item[2]);})
    ]))),body:SafeArea(child:RefreshIndicator(onRefresh:store.refresh,child:ListView(physics:const AlwaysScrollableScrollPhysics(parent:BouncingScrollPhysics()),padding:const EdgeInsets.all(20),children:[
      slide(0,Builder(builder:(c)=>Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
        IconButton(icon:SvgPicture.asset('lib/homeScreen/assets/icons/hamburgerIcon.svg',height:36,color:Theme.of(c).colorScheme.onSurface),onPressed:()=>Scaffold.of(c).openDrawer()),
        const Flexible(child:OliveWordmark(width:105)),
        Row(children:[IconButton(icon:const Icon(Icons.notifications_none),onPressed:()=>go(c,const AlertPage())),GestureDetector(onTap:()=>go(c,const ProfilePage()),child:const CircleAvatar(radius:24,backgroundColor:primaryColor,child:Icon(Icons.person,color:Colors.black)))])
      ]))),
      const SizedBox(height:20),
      slide(1,Stack(alignment:Alignment.centerRight,children:[Align(alignment:Alignment.centerLeft,child:Container(width:MediaQuery.of(context).size.width*.75,height:150,padding:const EdgeInsets.only(left:30),decoration:BoxDecoration(color:primaryColor,borderRadius:BorderRadius.circular(36)),alignment:Alignment.centerLeft,child:const Text('Find your\nPerfect job',style:TextStyle(fontSize:30,fontWeight:FontWeight.w500,color:Colors.black)))),Container(padding:const EdgeInsets.symmetric(vertical:20,horizontal:4),decoration:BoxDecoration(color:oliveSurface(context),borderRadius:BorderRadius.circular(36)),child:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(icon:SvgPicture.asset('lib/homeScreen/assets/icons/search.svg',height:30,color:Theme.of(context).colorScheme.onSurface),onPressed:()=>go(context,const JobListPage())),IconButton(icon:SvgPicture.asset('lib/homeScreen/assets/icons/mic.svg',height:30,color:Theme.of(context).colorScheme.onSurface),onPressed:()async{try{final q=await native.invokeMethod<String>('voice');if(q!=null&&q.isNotEmpty)go(context,JobListPage(initialQuery:q));}catch(_){go(context,const JobListPage());}})]))])),
      const SizedBox(height:16),
      if(store.loading)const LinearProgressIndicator(color:primaryColor),
      if(store.error.isNotEmpty)ListTile(title:Text(store.error),trailing:IconButton(onPressed:store.refresh,icon:const Icon(Icons.refresh))),
      slide(2,heading('Popular job',()=>go(context,const JobListPage()))),
      const SizedBox(height:16),
      slide(2,jobs.isEmpty?section('Live government vacancies',const Text('Pull down to refresh the live sources. No sample vacancies are shown.')):featured(context,jobs.first)),
      const SizedBox(height:20),
      slide(3,heading('Latest jobs',()=>go(context,const JobListPage()))),
      const SizedBox(height:12),
      ...jobs.take(6).map((j)=>jobTile(context,j)),
      section('Your career toolkit',Wrap(spacing:8,runSpacing:8,children:[for(final item in <List<dynamic>>[['Profile',const ProfilePage()],['Resumes',const ResumePage()],['Applications',const ApplicationsPage()],['Exam prep',const PrepPage()],['Official sites',const PortalsPage()]])ActionChip(backgroundColor:primaryColor,label:Text(item[0],style:const TextStyle(color:Colors.black)),onPressed:()=>go(context,item[1]))]))
    ]))));
  });
}
Widget heading(String title,VoidCallback tap)=>Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(title,style:const TextStyle(fontSize:26)),ActionChip(label:const Text('See all'),onPressed:tap)]);
Widget featured(BuildContext c,Vacancy j)=>InkWell(onTap:()=>details(c,j),borderRadius:BorderRadius.circular(36),child:Container(padding:const EdgeInsets.all(26),decoration:BoxDecoration(color:byjusColor,borderRadius:BorderRadius.circular(36)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[const Icon(Icons.account_balance,color:Colors.white,size:44),const SizedBox(width:12),Expanded(child:Text(j.source,style:const TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.bold))),ElevatedButton(style:ElevatedButton.styleFrom(primary:Colors.black,onPrimary:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16))),onPressed:()=>details(c,j),child:const Text('Apply'))]),const SizedBox(height:20),Text(j.title,maxLines:3,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:19,fontWeight:FontWeight.bold)),Text(j.type,style:const TextStyle(color:Colors.white70))])));
Widget jobTile(BuildContext c,Vacancy j)=>Container(margin:const EdgeInsets.only(bottom:12),decoration:BoxDecoration(color:oliveSurface(c),borderRadius:BorderRadius.circular(20),boxShadow:isDark(c)?const []:[BoxShadow(color:Colors.grey.shade200,blurRadius:5)]),child:ListTile(contentPadding:const EdgeInsets.all(12),leading:Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:oliveMutedSurface(c),borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.account_balance_outlined)),title:Text(j.title,maxLines:3,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('${j.type} • ${j.source}'),trailing:Container(padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:Colors.black,borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.arrow_forward,color:Colors.white)),onTap:()=>details(c,j)));
void details(BuildContext context,Vacancy j)=>showModalBottomSheet(context:context,isScrollControlled:true,backgroundColor:Colors.transparent,builder:(c)=>AnimatedBuilder(animation:store,builder:(c,_)=>Container(height:MediaQuery.of(c).size.height*.86,padding:const EdgeInsets.all(24),decoration:BoxDecoration(color:oliveSurface(c),borderRadius:const BorderRadius.vertical(top:Radius.circular(50))),child:Column(children:[Container(width:44,height:5,decoration:BoxDecoration(color:Colors.grey.shade300,borderRadius:BorderRadius.circular(8))),Row(mainAxisAlignment:MainAxisAlignment.end,children:[IconButton(tooltip:'Save job',icon:Icon(store.saved.contains(j.url)?Icons.bookmark:Icons.bookmark_border),onPressed:(){if(!store.saved.add(j.url))store.saved.remove(j.url);store.update();}),IconButton(icon:const Icon(Icons.close),onPressed:()=>Navigator.pop(c))]),Expanded(child:ListView(children:[const CircleAvatar(radius:36,backgroundColor:primaryColor,child:Icon(Icons.account_balance,color:Colors.black,size:36)),const SizedBox(height:16),Text(j.title,textAlign:TextAlign.center,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),Text('${j.source} • ${j.type}',textAlign:TextAlign.center),const SizedBox(height:20),section('About the job',Text(j.summary.isEmpty?'Open the source notice for full details.':j.summary)),section('Eligibility & deadline',const Text('Check the official recruitment notice for education, age, category relaxation, salary, fees and last date. Feed listings are not independently verified.')),Text(j.date,style:const TextStyle(color:Colors.grey))])),action('Apply / official links',()=>go(c,ApplyPage(job:j))),TextButton(onPressed:(){store.applied[j.url]='Applied';store.update();ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Marked as applied locally')));},child:const Text('I have applied • Track application')) ]))));
class JobListPage extends StatefulWidget {final bool savedOnly;final String initialQuery;const JobListPage({Key? key,this.savedOnly=false,this.initialQuery='' }):super(key:key);@override State<JobListPage> createState()=>_JobListPageState();}
class _JobListPageState extends State<JobListPage>{late String query;String filter='All',sort='Latest';@override void initState(){super.initState();query=widget.initialQuery;}
@override Widget build(BuildContext c)=>AnimatedBuilder(animation:store,builder:(c,_){final list=store.jobs.where((j)=>(!widget.savedOnly||store.saved.contains(j.url))&&(filter=='All'||j.type==filter)&&('${j.title} ${j.summary}'.toLowerCase().contains(query.toLowerCase()))).toList();if(sort=='A–Z')list.sort((a,b)=>a.title.compareTo(b.title));else list.sort((a,b){DateTime? date(String v){try{return HttpDate.parse(v);}catch(_){return DateTime.tryParse(v);}}return (date(b.date)??DateTime(1970)).compareTo(date(a.date)??DateTime(1970));});return Scaffold(appBar:AppBar(title:Text(widget.savedOnly?'Saved jobs':'Explore jobs')),body:Column(children:[Padding(padding:const EdgeInsets.all(16),child:TextFormField(initialValue:query,onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Job, education, state, salary'))),SingleChildScrollView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:16),child:Row(children:['All','Office / IT','Railways','Banking','Defence','Teaching','Other jobs','Admit cards','Results'].map((x)=>Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(label:Text(x,style:filter==x?const TextStyle(color:Colors.black):null),selected:filter==x,selectedColor:primaryColor,onSelected:(_)=>setState(()=>filter=x)))).toList())),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Padding(padding:const EdgeInsets.all(16),child:Text('${list.length} listings')),DropdownButton<String>(value:sort,items:['Latest','A–Z'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(x)=>setState(()=>sort=x!)),IconButton(onPressed:store.refresh,icon:const Icon(Icons.refresh))]),Expanded(child:RefreshIndicator(onRefresh:store.refresh,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:[if(list.isEmpty)const Center(child:Text('No matching listings')), ...list.map((j)=>jobTile(c,j))])))]));});}
class ProfilePage extends StatefulWidget {const ProfilePage({Key? key}):super(key:key);@override State<ProfilePage> createState()=>_ProfilePageState();}
class _ProfilePageState extends State<ProfilePage>{final fields=['Full name','Email','Phone','Date of birth','Category','State','District','Qualification','University / School','Graduation year','Skills','Experience','Preferred roles','Minimum salary','Address'];late Map<String,TextEditingController> controllers;
@override void initState(){super.initState();controllers={for(final k in fields)k:TextEditingController(text:store.profile[k]?.toString()??'')};}
@override void dispose(){for(final c in controllers.values)c.dispose();super.dispose();}
@override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('My profile')),body:ListView(padding:const EdgeInsets.all(20),children:[const CircleAvatar(radius:40,backgroundColor:primaryColor,child:Icon(Icons.person,size:40,color:Colors.black)),const SizedBox(height:16),const Text('Your details stay on this device.',textAlign:TextAlign.center),const SizedBox(height:16),for(final k in fields)Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:controllers[k],keyboardType:k=='Phone'?TextInputType.phone:k=='Email'?TextInputType.emailAddress:TextInputType.text,decoration:InputDecoration(labelText:k,border:OutlineInputBorder(borderRadius:BorderRadius.circular(20))))),action('Save profile',(){store.profile={for(final k in fields)k:controllers[k]!.text.trim()};store.update();ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Profile saved')));})]));}
class ApplicationsPage extends StatelessWidget{const ApplicationsPage({Key? key}):super(key:key);@override Widget build(BuildContext c)=>AnimatedBuilder(animation:store,builder:(c,_)=>Scaffold(appBar:AppBar(title:const Text('Applications')),body:ListView(padding:const EdgeInsets.all(20),children:[if(store.applied.isEmpty)const Text('Open a job and mark it as applied to track it.'),for(final j in store.jobs.where((j)=>store.applied.containsKey(j.url)))section(j.title,Column(children:[DropdownButton<String>(value:store.applied[j.url],isExpanded:true,items:['Applied','Exam scheduled','Interview','Selected','Rejected'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(x){store.applied[j.url]=x!;store.update();}),TextButton(onPressed:()=>openLink(c,j.url),child:const Text('Open notice')),TextButton(onPressed:(){store.applied.remove(j.url);store.update();},child:const Text('Remove tracking'))]))])));}
class ResumePage extends StatelessWidget{const ResumePage({Key? key}):super(key:key);@override Widget build(BuildContext c)=>AnimatedBuilder(animation:store,builder:(c,_)=>Scaffold(appBar:AppBar(title:const Text('Resumes & documents')),body:ListView(padding:const EdgeInsets.all(20),children:[section('Resume builder',Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(store.profile['Full name']?.toString().isNotEmpty==true?store.profile['Full name']:'Complete your profile to generate a resume.'),const SizedBox(height:10),action('Edit resume details',()=>go(c,const ProfilePage())),const SizedBox(height:10),action('Export resume PDF',()async{if((store.profile['Full name']??'').toString().trim().isEmpty){go(c,const ProfilePage());return;}try{await native.invokeMethod('resume',jsonEncode(store.profile));}catch(_){ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Unable to export PDF')));}})])),section('Document vault',Column(children:[for(final d in store.documents)ListTile(leading:const Icon(Icons.insert_drive_file_outlined),title:Text(d.split('|').first),onTap:()async{try{await native.invokeMethod('document',d.split('|').last);}catch(_){ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Unable to open document')));}},trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:(){store.documents.remove(d);store.update();})),action('Add document',()async{try{final d=await native.invokeMethod<String>('pick');if(d!=null&&!store.documents.contains(d)){store.documents.add(d);store.update();}}catch(_){ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Unable to select document')));}})]))])));}
class AlertPage extends StatelessWidget{const AlertPage({Key? key}):super(key:key);@override Widget build(BuildContext c)=>AnimatedBuilder(animation:store,builder:(c,_)=>Scaffold(appBar:AppBar(title:const Text('Notifications')),body:ListView(padding:const EdgeInsets.all(20),children:[SwitchListTile(title:const Text('New vacancy alerts'),subtitle:const Text('Automatic background checks when Android permits'),value:store.notifications,onChanged:(v){store.notifications=v;store.update();native.invokeMethod('schedule',v);}),action('Check for new jobs',store.refresh),const SizedBox(height:16),if(store.alerts.isEmpty)const Text('No new alerts yet.'),...store.alerts.map((a)=>ListTile(leading:const Icon(Icons.notifications_none),title:Text(a))),TextButton(onPressed:(){store.alerts.clear();store.update();},child:const Text('Clear alerts'))])));}
class PortalsPage extends StatelessWidget{const PortalsPage({Key? key}):super(key:key);@override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Official portals')),body:ListView(padding:const EdgeInsets.all(20),children:portals.entries.map((e)=>section(e.key,ListTile(title:Text(e.value),trailing:const Icon(Icons.open_in_new),onTap:()=>openLink(c,e.value)))).toList()));}
class PrepPage extends StatelessWidget{const PrepPage({Key? key}):super(key:key);@override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Exam preparation')),body:ListView(padding:const EdgeInsets.all(20),children:[section('Practice',Column(children:[const Text('Practice foundational aptitude questions with instant explanations.'),const SizedBox(height:12),action('Start practice quiz',()=>go(c,const QuizPage()))])),section('Official syllabus & papers',Column(children:[for(final e in portals.entries.take(5))ListTile(title:Text(e.key),subtitle:const Text('Syllabus, notices and official resources'),trailing:const Icon(Icons.open_in_new),onTap:()=>openLink(c,e.value))])),section('Study resources',Column(children:[ListTile(title:const Text('SWAYAM'),subtitle:const Text('Free online learning'),onTap:()=>openLink(c,'https://swayam.gov.in/')),ListTile(title:const Text('NCERT textbooks'),onTap:()=>openLink(c,'https://ncert.nic.in/textbook.php'))]))]));}
class QuizPage extends StatefulWidget{const QuizPage({Key? key}):super(key:key);@override State<QuizPage> createState()=>_QuizPageState();}
class _QuizPageState extends State<QuizPage>{int i=0,score=0;int? selected;final q=[['25% of 240 is?','40','60','80','100','1','240 × 0.25 = 60'],['Which part of a computer executes instructions?','RAM','CPU','SSD','Monitor','1','The CPU executes instructions.'],['Find the next number: 2, 4, 8, 16','18','24','32','36','2','Each term is doubled.'],['What is 3/4 as a percentage?','25%','50%','75%','80%','2','3 ÷ 4 × 100 = 75%.'],['Which is volatile memory?','ROM','SSD','RAM','DVD','2','RAM loses contents when power is removed.']];
@override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Aptitude practice')),body:Padding(padding:const EdgeInsets.all(20),child:i==q.length?Column(children:[Text('Score: $score / ${q.length}',style:const TextStyle(fontSize:30,fontWeight:FontWeight.bold)),action('Try again',()=>setState((){i=0;score=0;selected=null;}))]):ListView(children:[LinearProgressIndicator(value:i/q.length,color:primaryColor),const SizedBox(height:24),Text(q[i][0],style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),for(var n=0;n<4;n++)RadioListTile<int>(value:n,groupValue:selected,title:Text(q[i][n+1]),onChanged:selected==null?(v)=>setState((){selected=v;if(v==int.parse(q[i][5]))score++;}):null),if(selected!=null)...[Text(q[i][6]),const SizedBox(height:12),action('Next',()=>setState((){i++;selected=null;}))]])));}

class ApplyPage extends StatefulWidget {
  final Vacancy job;
  const ApplyPage({Key? key,required this.job}):super(key:key);
  @override State<ApplyPage> createState()=>_ApplyPageState();
}
class _ApplyPageState extends State<ApplyPage> {
  List<MapEntry<String,String>> links=[];
  bool busy=true;
  @override void initState(){super.initState();fetch();}
  Future<void> fetch() async {
    final found=<String,String>{};
    try {
      final body=await getText(widget.job.url);
      final a=RegExp(r"""<a\b[^>]*href\s*=\s*["']([^"']+)["'][^>]*>(.*?)</a>""",caseSensitive:false,dotAll:true);
      for(final m in a.allMatches(body)){
        final label=clean(m.group(2)??'');
        if(!RegExp(r'apply online|apply here|application form|official website|official notification|official notice|download notification',caseSensitive:false).hasMatch(label))continue;
        final u=Uri.parse(widget.job.url).resolve(m.group(1)!.replaceAll('&amp;','&'));
        if(u.scheme!='https'||u.host==Uri.parse(widget.job.url).host||u.host.contains('freejobalert')||u.host.contains('indgovtjobs'))continue;
        found[u.toString()]=label;
      }
    }catch(_){}
    if(mounted)setState((){links=found.entries.map((e)=>MapEntry(e.value,e.key)).take(15).toList();busy=false;});
  }
  @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Apply for a job')),body:ListView(padding:const EdgeInsets.all(20),children:[
    section(widget.job.title,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Review the recruitment notice and confirm eligibility on the official website before submitting any personal details or payment.'),const SizedBox(height:12),action('Open complete source notice',()=>openLink(c,widget.job.url))])),
    section('Application and notification links',Column(children:[if(busy)const CircularProgressIndicator(color:byjusColor),if(!busy&&links.isEmpty)const Text('No direct link could be extracted. The source notice includes the application instructions.'),for(final link in links)ListTile(title:Text(link.key),subtitle:Text(Uri.parse(link.value).host),trailing:const Icon(Icons.open_in_new),onTap:()=>openLink(c,link.value))])),
    action('Mark as applied',(){store.applied[widget.job.url]='Applied';store.update();ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Added to application tracker')));})
  ]));
}
