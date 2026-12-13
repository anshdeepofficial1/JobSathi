import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:xml/xml.dart';
import 'constants.dart';
import 'brand.dart';
import 'job_data.dart';
import 'notice_parser.dart';
import 'olive_match.dart';
import 'portfolio.dart';
import 'career_profile.dart';
import 'setup.dart';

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
  final String title, url, source, summary, date, sector, employer, domain, location, employment, workplace, applyUrl, salary;
  Vacancy(this.title,this.url,this.source,this.summary,this.date,{this.sector='Government',String? employer,String? domain,this.location='',this.employment='',this.workplace='',this.applyUrl='',this.salary='' }):employer=employer??employerFor(title),domain=domain??employerDomains[employer??employerFor(title)]??'';
  factory Vacancy.from(Map x)=>Vacancy(x['title']??'',x['url']??'',x['source']??'',x['summary']??'',x['date']??'',sector:x['sector']??'Government',employer:x['employer'],domain:x['domain'],location:x['location']??'',employment:x['employment']??'',workplace:x['workplace']??'',applyUrl:x['applyUrl']??'',salary:x['salary']??'');
  Map<String,String> toJson()=>{'title':title,'url':url,'source':source,'summary':summary,'date':date,'sector':sector,'employer':employer,'domain':domain,'location':location,'employment':employment,'workplace':workplace,'applyUrl':applyUrl,'salary':salary};
  String get type=>sector=='Private'?'Private jobs':category(title);
  bool get isJob=>type!='Results' && type!='Admit cards';
}
Future<String> getText(String url) async {
  final client=HttpClient()..connectionTimeout=const Duration(seconds:12);
  try {
    final request=await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds:15));
    request.headers.set('User-Agent','Olive/1.0 RSS Reader');
    final response=await request.close().timeout(const Duration(seconds:20));
    if(response.statusCode!=200) throw HttpException('HTTP ${response.statusCode}');
    if(response.contentLength>4000000)throw const FormatException('Source response too large');
    return await (()async{final bytes=<int>[];await for(final chunk in response){if(bytes.length+chunk.length>4000000)throw const FormatException('Source response too large');bytes.addAll(chunk);}return utf8.decode(bytes);})().timeout(const Duration(seconds:20));
  } finally {client.close(force:true);}
}
Future<List<Vacancy>> feed(String name,String url) async => parseFeed(name,await getText(url));
List<Vacancy> parseFeed(String name,String raw) {
  final doc=XmlDocument.parse(raw);
  if(doc.rootElement.name.local!='rss'||doc.rootElement.getElement('channel')==null)throw const FormatException('Expected RSS channel');
  final items=doc.rootElement.getElement('channel')!.findElements('item');
  String val(XmlElement e,String k)=>e.getElement(k)?.text??'';
  return items.map((e){
    final title=clean(val(e,'title')),url=val(e,'link').trim(),description=val(e,'description');
    final domain=employerDomains[employerFor(title)]??'';
    final applications=extractNoticeLinks(description,url,government:true,employerDomain:domain).applications;
    return Vacancy(title,url,name,noticeLines(description).join('\n'),val(e,'pubDate'),applyUrl:applications.isEmpty?'':applications.first);
  }).where((j)=>j.title.isNotEmpty && ['http','https'].contains(Uri.tryParse(j.url)?.scheme)).toList();
}
class SathiStore extends ChangeNotifier {
  Map<String,dynamic> profile={};
  List<Vacancy> jobs=[];
  /// Real listings from the latest successful fetch, excluding retained cache entries.
  List<Vacancy> latestFetchedJobs=[];
  Set<String> saved={};
  Map<String,String> applied={};
  List<String> alerts=[];
  List<String> documents=[];
  bool notifications=true, loading=false, ready=false;
  Map<String,String> reminders={};
  String error='';
  final Map<String,String> sourceCheckedAt={};
  final Set<String> cachedOnly={};
  bool savingFailed=false;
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
      reminders=Map<String,String>.from(m['reminders']??{});
      sourceCheckedAt.addAll(Map<String,String>.from(m['sourceCheckedAt']??{}));
      cachedOnly.addAll(jobs.map((j)=>j.url));
    } catch (_) {}
    try{final recent=await native.invokeMethod<List<dynamic>>('backgroundAlerts');if(recent!=null){for(final a in recent.reversed){if(!alerts.contains(a.toString()))alerts.insert(0,a.toString());}}}catch(_){} ready=true;notifyListeners();
  }
  Future<void> persist() async {
    await native.invokeMethod('save',jsonEncode({'profile':profile,'jobs':jobs.map((j)=>j.toJson()).toList(),'saved':saved.toList(),'applied':applied,'alerts':alerts,'documents':documents,'notifications':notifications,'reminders':reminders,'sourceCheckedAt':sourceCheckedAt,'cachedOnly':cachedOnly.toList()}));
  }
  Future<void> refresh() async {
    if(loading)return;
    loading=true;error='';notifyListeners();
    try{
    final previous=jobs.map((j)=>j.url).toSet();
    final healthy=<String>{};
    final failedSources=<String>{};
    Future<List<Vacancy>> fetchSource(String name,Future<List<Vacancy>> Function() fetch) async {
      try {
        final result=await fetch();
        healthy.add(name);
        sourceCheckedAt[name]=DateTime.now().toUtc().toIso8601String();
        return result;
      }catch(_){failedSources.add(name);return <Vacancy>[];}
    }
    final fetched=await Future.wait<List<Vacancy>>([
      ...sources.entries.map((e)=>fetchSource(e.key,()=>feed(e.key,e.value))),
      ...privateBoards.entries.map((e)=>fetchSource('${e.key} careers',()async=>parseLever(e.key,await getText('https://api.lever.co/v0/postings/${e.value[0]}?mode=json')).map((m)=>Vacancy.from(m)).toList()))
    ]);
    final fresh=<String,Vacancy>{};
    for(final list in fetched){for(final j in list){fresh[j.url]=j;}}
    latestFetchedJobs=fresh.values.where((j)=>j.isJob).toList(growable:false);
    // A successful empty response is different from a failed fetch. Retain
    // tracked jobs and failed-source cache, but never represent them as new.
    final added=fresh.values.where((j)=>!previous.contains(j.url)&&matches(j)).toList();
    cachedOnly.clear();
    for(final j in jobs){
      if(!fresh.containsKey(j.url)&&(saved.contains(j.url)||applied.containsKey(j.url)||reminders.containsKey(j.url)||!healthy.contains(j.source))){
        fresh[j.url]=j;
        cachedOnly.add(j.url);
      }
    }
    jobs=fresh.values.toList();
    if(healthy.isEmpty){
      error='Sources unavailable. Showing saved or cached listings, if any. Refresh when online.';
    }else if(failedSources.isNotEmpty){
      error='${failedSources.length} of ${healthy.length+failedSources.length} sources unavailable. Cached listings may be outdated.';
    }else if(jobs.isEmpty){
      error='Sources checked. No current listings returned.';
    }
    if(profile['Setup complete']==true&&previous.isNotEmpty&&added.isNotEmpty){
        alerts.insert(0,'${added.length} new vacancies • ${DateTime.now().toLocal().toString().substring(0,16)}');
        if(notifications) await native.invokeMethod('notify','${added.length} new vacancies available').catchError((_)=>null);
      }
      if(alerts.length>50)alerts=alerts.take(50).toList();
    try{await persist();savingFailed=false;}catch(_){savingFailed=true;}
    }catch(_){error='Could not refresh job sources. Please try again.';}finally{loading=false;notifyListeners();}
  }
  void update(){notifyListeners();persist().then((_){if(savingFailed){savingFailed=false;notifyListeners();}}).catchError((_){savingFailed=true;notifyListeners();});}
  bool matches(Vacancy j)=>j.isJob&&matchesPreferences(profile,sector:j.sector,title:j.title,category:j.type,location:j.location,salary:j.salary.isNotEmpty?j.salary:(extractRequirements(j.summary)['Salary']??''),employment:j.employment,workplace:j.workplace,summary:j.summary,ageRequirement:extractRequirements(j.summary)['Age requirement']??'',experienceRequirement:extractRequirements(j.summary)['Experience']??'');
}
final store=SathiStore();
Future<void> openLink(BuildContext context,String url) async {
  final uri=Uri.tryParse(url);
  if(uri==null||!['http','https'].contains(uri.scheme))return;
  try{await native.invokeMethod('open',url);}catch(_){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to open link')));}
}
void go(BuildContext c,Widget page)=>Navigator.push(c,MaterialPageRoute(builder:(_)=>page));
Widget action(String title,VoidCallback onTap)=>ElevatedButton(onPressed:onTap,style:ElevatedButton.styleFrom(backgroundColor:primaryColor,foregroundColor:Colors.black,minimumSize:const Size(double.infinity,54),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24))),child:Text(title));
Widget section(String title,Widget child)=>Builder(builder:(context)=>Container(margin:const EdgeInsets.only(bottom:16),padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:oliveSurface(context),borderRadius:BorderRadius.circular(24),boxShadow:isDark(context)?const []:const [BoxShadow(color:Colors.black12,blurRadius:6)]),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(title,style:const TextStyle(fontSize:21,fontWeight:FontWeight.bold)),const SizedBox(height:12),child])));
class SathiHome extends StatefulWidget {const SathiHome({Key? key}):super(key:key);@override State<SathiHome> createState()=>_SathiHomeState();}
class _SathiHomeState extends State<SathiHome> {
  int selected=0;
  final scaffoldKey=GlobalKey<ScaffoldState>();
  @override void initState(){super.initState();if(!store.ready){store.load().then((_)=>store.refresh());}}
  void select(int value){setState(()=>selected=value);}
  void drawerTab(int i){Navigator.pop(context);select(i);}
  void drawerPage(Widget page){Navigator.pop(context);go(context,page);}
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:store,builder:(context,_) {
    final jobs=store.jobs.where(store.matches).toList();
    final government=jobs.where((j)=>j.sector=='Government').toList();
    final private=jobs.where((j)=>j.sector=='Private').toList();
    final home=RefreshIndicator(onRefresh:store.refresh,child:ListView(physics:const AlwaysScrollableScrollPhysics(parent:BouncingScrollPhysics()),padding:const EdgeInsets.fromLTRB(20,12,20,20),children:[
      Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(color:primaryColor,borderRadius:BorderRadius.circular(36)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Your next\ncareer starts here.',style:TextStyle(fontSize:29,fontWeight:FontWeight.w700,color:Colors.black,height:1.1)),
        const SizedBox(height:10),Text('Personalized for ${(store.profile['Full name']??'you').toString().split(' ').firstOrNull??'you'}',style:const TextStyle(color:Colors.black87)),const SizedBox(height:20),
        Row(children:[Expanded(child:ElevatedButton.icon(style:ElevatedButton.styleFrom(backgroundColor:Colors.black,foregroundColor:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24)),minimumSize:const Size(0,48)),onPressed:()=>select(1),icon:const Icon(Icons.search),label:const Text('Find jobs'))),const SizedBox(width:10),Material(color:Colors.white,shape:const CircleBorder(),child:IconButton(color:Colors.black,tooltip:'Voice search',icon:const Icon(Icons.mic_none),onPressed:()async{try{final q=await native.invokeMethod<String>('voice');if(q!=null&&q.isNotEmpty&&mounted)go(context,JobListPage(initialQuery:q));}catch(_){if(mounted)select(1);}}))])
      ])),
      const SizedBox(height:20),
      if(store.loading)const LinearProgressIndicator(color:primaryColor),
      if(store.savingFailed)ListTile(title:const Text('Changes could not be saved to this device.'),trailing:TextButton(onPressed:store.update,child:const Text('Retry save'))),
      if(store.error.isNotEmpty)ListTile(title:Text(store.error),trailing:IconButton(onPressed:store.refresh,icon:const Icon(Icons.refresh))),
      section('Your preferences',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text([store.profile['Career sector']??'Both sectors',if((store.profile['Preferred roles']??'').toString().isNotEmpty)store.profile['Preferred roles'],if((store.profile['Preferred locations']??'').toString().isNotEmpty)store.profile['Preferred locations']].join(' • ')),Text('${jobs.length} matching listings'),TextButton.icon(onPressed:()=>go(context,const CareerSetup(editing:true)),icon:const Icon(Icons.tune),label:const Text('Edit preferences'))])),
      const SizedBox(height:24),
      heading('Recommended for you',()=>select(1)),
      const SizedBox(height:12),
      if(jobs.isEmpty)section('No matching jobs yet',Column(children:[const Text('Try adjusting your preferences or refresh to check for new opportunities. No unrelated jobs are added to your home feed.'),TextButton(onPressed:()=>go(context,const CareerSetup(editing:true)),child:const Text('Adjust preferences'))])),
      if(government.isNotEmpty)featured(context,government.first),
      if(private.isNotEmpty)...[const SizedBox(height:12),featured(context,private.first)],
      const SizedBox(height:24),
      heading('More matching jobs',()=>select(1)),const SizedBox(height:12),
      ...[for(var i=0;i<6;i++)...[if(i<government.length)government[i],if(i<private.length)private[i]]].take(8).map((j)=>jobTile(context,j)),
      section('Your career toolkit',Wrap(spacing:8,runSpacing:8,children:[for(final item in <List<dynamic>>[['Profile',const PortfolioPage()],['Resumes',const ResumePage()],['ATS check',const AtsPage()],['Premium',const PremiumPage()],['Applications',const ApplicationsPage()],['Exam prep',const PrepPage()],['Official sites',const PortalsPage()]])ActionChip(backgroundColor:primaryColor,label:Text(item[0],style:const TextStyle(color:Colors.black)),onPressed:()=>go(context,item[1]))]))
    ]));
    final pages=[home,const JobListPage(),const JobListPage(savedOnly:true),const ApplicationsPage(),const PortfolioPage()];
    final labels=['Home','Explore','Saved','Applied','Profile'];
    final icons=[Icons.home_outlined,Icons.search,Icons.bookmark_border,Icons.assignment_outlined,Icons.person_outline];
    return Scaffold(key:scaffoldKey,
      drawer:Drawer(child:SafeArea(child:ListView(padding:const EdgeInsets.symmetric(horizontal:12),children:[
      const Padding(padding:EdgeInsets.symmetric(vertical:12),child:OliveBrandBanner()),
      Padding(padding:const EdgeInsets.all(12),child:Row(children:[const CircleAvatar(backgroundColor:primaryColor,child:Icon(Icons.person_outline,color:Colors.black)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text((store.profile['Full name']??'').toString().trim().isEmpty?'Your career space':store.profile['Full name'].toString(),style:const TextStyle(fontWeight:FontWeight.bold)),const Text('Your profile & preferences',style:TextStyle(fontSize:12))]))])),
      const Divider(),const Padding(padding:EdgeInsets.fromLTRB(12,10,12,6),child:Text('EXPLORE',style:TextStyle(fontSize:11,fontWeight:FontWeight.bold,letterSpacing:1.4))),
      for(var i=0;i<labels.length;i++)ListTile(shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)),selected:i==selected,selectedTileColor:primaryColor,selectedColor:Colors.black,leading:Icon(icons[i]),title:Text(labels[i]),onTap:()=>drawerTab(i)),
      const Divider(),const Padding(padding:EdgeInsets.fromLTRB(12,10,12,6),child:Text('CAREER TOOLS',style:TextStyle(fontSize:11,fontWeight:FontWeight.bold,letterSpacing:1.4))),
      for(final item in <List<dynamic>>[[Icons.description_outlined,'Resumes & documents',const ResumePage()],[Icons.school_outlined,'Exam preparation',const PrepPage()],[Icons.fact_check_outlined,'Resume & ATS check',const AtsPage()],[Icons.workspace_premium_outlined,'Olive Premium',const PremiumPage()],[Icons.notifications_none,'Notifications',const AlertPage()],[Icons.public,'Official portals',const PortalsPage()],[Icons.settings_brightness_outlined,'Appearance',const AppearancePage()]])ListTile(shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)),leading:Icon(item[0]),title:Text(item[1]),trailing:const Icon(Icons.chevron_right),onTap:()=>drawerPage(item[2])),
      const Divider(),const Padding(padding:EdgeInsets.all(12),child:Text('Olive • Careers, simplified.',style:TextStyle(fontSize:12)))
      ]))),
      appBar:AppBar(leading:IconButton(tooltip:'Open menu',icon:SvgPicture.asset('lib/homeScreen/assets/icons/hamburgerIcon.svg',height:30,color:Theme.of(context).colorScheme.onSurface),onPressed:()=>scaffoldKey.currentState?.openDrawer()),title:const OliveWordmark(width:105),centerTitle:true,actions:[IconButton(tooltip:'Notifications',icon:const Icon(Icons.notifications_none),onPressed:()=>go(context,const AlertPage())),const SizedBox(width:6)]),
      body:SafeArea(top:false,child:KeyedSubtree(key:ValueKey(selected),child:pages[selected])),
      bottomNavigationBar:SafeArea(top:false,child:Container(margin:const EdgeInsets.fromLTRB(12,5,12,8),padding:const EdgeInsets.symmetric(horizontal:5,vertical:8),decoration:BoxDecoration(color:isDark(context)?const Color(0xFF252525):const Color(0xFF171717),borderRadius:BorderRadius.circular(30)),child:Row(children:[for(var i=0;i<labels.length;i++)Expanded(child:InkWell(borderRadius:BorderRadius.circular(22),onTap:()=>select(i),child:Padding(padding:const EdgeInsets.symmetric(vertical:3),child:Column(mainAxisSize:MainAxisSize.min,children:[AnimatedContainer(duration:const Duration(milliseconds:180),padding:const EdgeInsets.symmetric(horizontal:15,vertical:8),decoration:BoxDecoration(color:i==selected?primaryColor:Colors.transparent,borderRadius:BorderRadius.circular(22)),child:Icon(icons[i],color:i==selected?Colors.black:Colors.white,size:23)),const SizedBox(height:3),Text(labels[i],style:TextStyle(color:i==selected?primaryColor:Colors.white70,fontSize:10,fontWeight:i==selected?FontWeight.bold:FontWeight.normal))]))))]))),
    );
  });
  Widget _sectorCard(String label,int count,IconData icon,VoidCallback tap)=>InkWell(onTap:tap,borderRadius:BorderRadius.circular(23),child:Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:oliveMutedSurface(context),borderRadius:BorderRadius.circular(23)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,size:28),const SizedBox(height:10),Text(label,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16)),Text('$count listings',style:const TextStyle(fontSize:12)),const SizedBox(height:4),const Icon(Icons.arrow_forward,size:17)])));
}
Widget heading(String title,VoidCallback tap)=>Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Flexible(child:Text(title,style:const TextStyle(fontSize:26))),ActionChip(label:const Text('See all'),onPressed:tap)]);
Widget featured(BuildContext c,Vacancy j)=>InkWell(onTap:()=>details(c,j),borderRadius:BorderRadius.circular(30),child:Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:j.sector=='Private'?const Color(0xFF232323):byjusColor,borderRadius:BorderRadius.circular(30)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[EmployerLogo(employer:j.employer,domain:j.domain,government:j.sector=='Government'),const SizedBox(width:12),Expanded(child:Text(j.employer,style:const TextStyle(color:Colors.white,fontSize:16,fontWeight:FontWeight.bold))),const Icon(Icons.north_east,color:Colors.white)]),const SizedBox(height:16),Text(j.title,maxLines:3,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:19,fontWeight:FontWeight.bold)),const SizedBox(height:6),Text('${j.sector} • ${j.location.isEmpty?j.type:j.location}',style:const TextStyle(color:Colors.white70)),if(j.salary.isNotEmpty)Text(j.salary,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white))])));
Widget jobTile(BuildContext c,Vacancy j)=>Container(margin:const EdgeInsets.only(bottom:12),decoration:BoxDecoration(color:oliveSurface(c),borderRadius:BorderRadius.circular(20),border:Border.all(color:Theme.of(c).dividerColor)),child:ListTile(contentPadding:const EdgeInsets.all(12),leading:EmployerLogo(employer:j.employer,domain:j.domain,government:j.sector=='Government'),title:Text(j.title,maxLines:3,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('${j.employer} • ${j.sector}${j.location.isEmpty?"":"\n${j.location}"}${store.cachedOnly.contains(j.url)?"\nCached / status unconfirmed":""}'),trailing:IconButton(tooltip:store.saved.contains(j.url)?'Unsave job':'Save job',icon:Icon(store.saved.contains(j.url)?Icons.bookmark:Icons.bookmark_border),onPressed:(){if(!store.saved.add(j.url))store.saved.remove(j.url);store.update();}),onTap:()=>details(c,j)));
void details(BuildContext context,Vacancy j)=>go(context,JobDetailsPage(job:j));
class JobDetailsPage extends StatefulWidget {
  final Vacancy job;
  const JobDetailsPage({Key? key,required this.job}):super(key:key);
  @override State<JobDetailsPage> createState()=>_JobDetailsPageState();
}
class _JobDetailsPageState extends State<JobDetailsPage> {
  Map<String,String> requirements={};
  List<String> applicationLinks=[],officialNotices=[];
  bool busy=false,failed=false;
  Vacancy get job=>widget.job;
  @override void initState(){super.initState();requirements=extractRequirements(job.summary);if(job.salary.isNotEmpty)requirements['Salary']=job.salary;if(job.applyUrl.isNotEmpty&&isDirectApplication(job.applyUrl,government:job.sector=='Government',employerDomain:job.domain,explicit:true))applicationLinks=[job.applyUrl];if(job.sector=='Government'||applicationLinks.isEmpty)loadNotice();}
  Future<void> loadNotice() async {
    setState(()=>busy=true);
    try{
      final raw=await getText(job.url);
      // Read table rows and paragraphs from the actual source notice, not unrelated navigation.
      final body=raw.replaceAll(RegExp(r'<(script|style|nav|header|footer)\b[^>]*>.*?</\1>',caseSensitive:false,dotAll:true),'');
      final extracted=extractRequirements(body);
      final links=extractNoticeLinks(body,job.url,government:job.sector=='Government',employerDomain:job.domain);
      if(mounted)setState((){requirements.addAll(extracted);applicationLinks={...applicationLinks,...links.applications}.toList();officialNotices=links.officialNotices;busy=false;failed=false;});
    }catch(_){if(mounted)setState((){busy=false;failed=true;});}
  }
  Future<void> remind(BuildContext c) async {
    final now=DateTime.now();
    final chosen=await showDatePicker(context:c,initialDate:now.add(const Duration(days:1)),firstDate:DateTime(now.year,now.month,now.day),lastDate:now.add(const Duration(days:365)));
    if(chosen==null||!c.mounted)return;
    final time=await showTimePicker(context:c,initialTime:const TimeOfDay(hour:9,minute:0));
    if(time==null||!c.mounted)return;
    final when=DateTime(chosen.year,chosen.month,chosen.day,time.hour,time.minute);
    if(!when.isAfter(DateTime.now())){ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Choose a future time.')));return;}
    try{
      final allowed=await native.invokeMethod<bool>('requestNotifications')??false;
      if(!allowed){if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Enable notifications before scheduling a reminder.')));return;}
      await native.invokeMethod('reminder',{'url':job.url,'title':job.title,'at':when.millisecondsSinceEpoch});
      store.reminders[job.url]=when.toIso8601String();store.saved.add(job.url);store.update();
      if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Reminder scheduled. Android may delay delivery to save battery.')));
    }catch(_){if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Could not schedule reminder. Try again.')));}
  }
  Widget detailRow(String name,String value,IconData icon)=>Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,size:21),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(name,style:const TextStyle(fontSize:12,color:Colors.grey)),const SizedBox(height:3),Text(value,style:const TextStyle(fontWeight:FontWeight.w600))]))]));
  @override Widget build(BuildContext c)=>AnimatedBuilder(animation:store,builder:(c,_)=>Scaffold(appBar:AppBar(title:const Text('Job details'),actions:[IconButton(tooltip:'Save job',icon:Icon(store.saved.contains(job.url)?Icons.bookmark:Icons.bookmark_border),onPressed:(){if(!store.saved.add(job.url))store.saved.remove(job.url);store.update();})]),
    body:ListView(padding:const EdgeInsets.all(20),children:[
      Center(child:EmployerLogo(employer:job.employer,domain:job.domain,size:84,government:job.sector=='Government')),const SizedBox(height:14),
      Text(job.title,textAlign:TextAlign.center,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),const SizedBox(height:6),
      Text('${job.employer} • ${job.sector}',textAlign:TextAlign.center),
      const SizedBox(height:20),
      if(store.cachedOnly.contains(job.url)) const Padding(padding:EdgeInsets.only(bottom:12),child:Text('Cached or tracked listing: its current recruitment status is unconfirmed. Check the official portal.')),
      section('Job overview',Column(children:[
        detailRow('Sector',job.sector,job.sector=='Government'?Icons.account_balance:Icons.business_center_outlined),
        detailRow('Location',job.location.isEmpty?'Not specified':job.location,Icons.location_on_outlined),
        detailRow('Employment type',job.employment.isEmpty?'Not specified':job.employment,Icons.schedule),
        if(job.workplace.isNotEmpty)detailRow('Workplace',job.workplace,Icons.laptop_mac),
        for(final item in <String,IconData>{'Salary':Icons.payments_outlined,'Age requirement':Icons.person_outline,'Experience':Icons.work_outline,'Qualification':Icons.school_outlined,'Vacancies':Icons.people_outline,'Deadline':Icons.event_outlined,'Exam date':Icons.calendar_today_outlined,'Application fee':Icons.receipt_long_outlined,if(job.sector=='Government')'SC application fee':Icons.account_balance_wallet_outlined,if(job.sector=='Government')'SC age relaxation':Icons.person_outline,'Selection process':Icons.fact_check_outlined,'Service bond':Icons.description_outlined,'Benefits':Icons.card_giftcard_outlined}.entries)
          detailRow(item.key,requirements[item.key]??(busy?'Checking notice…':'Not specified in published listing'),item.value),
        if(busy)const LinearProgressIndicator(),
        if(failed)TextButton.icon(onPressed:loadNotice,icon:const Icon(Icons.refresh),label:const Text('Retry notice details')),
      ])),
      section('Olive Match',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Compare your saved profile with evidence from the listing. This is an advisory check, not a confirmation of eligibility.'),
        const SizedBox(height:8),
        for(final check in compareVacancy(store.profile,requirements,summary:job.summary,government:job.sector=='Government'))
          ListTile(contentPadding:EdgeInsets.zero,
            leading:Icon(check.state==MatchState.aligned?Icons.check_circle_outline:check.state==MatchState.review?Icons.info_outline:Icons.help_outline),
            title:Text(check.title),
            subtitle:Text([if(check.evidence.isNotEmpty)check.evidence,check.guidance].join('\n')),
          ),
        TextButton.icon(onPressed:()=>go(c,const CareerSetup(editing:true)),icon:const Icon(Icons.edit_outlined),label:const Text('Update my profile')),
      ])),
      section('Job description & responsibilities',Text(job.summary.isEmpty?'Read the complete source notice for role responsibilities.':job.summary)),
      section('Official application',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        if(busy)const Text('Checking the recruitment notice for the direct application link.'),
        if(!busy&&applicationLinks.isEmpty)const Text('No direct official application link is available from this notice. Olive will not redirect you to an aggregator as an application.'),
        for(final link in applicationLinks)ListTile(contentPadding:EdgeInsets.zero,leading:Icon(job.sector=='Government'?Icons.account_balance_outlined:Icons.business_center_outlined),title:const Text('Apply on recruitment portal'),subtitle:Text(Uri.parse(link).host),trailing:const Icon(Icons.open_in_new),onTap:()=>openLink(c,link)),
        for(final link in officialNotices)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.description_outlined),title:const Text('Official recruitment notice / website'),subtitle:Text(Uri.parse(link).host),trailing:const Icon(Icons.open_in_new),onTap:()=>openLink(c,link)),
      ])),
      section('Source & verification',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(job.source),if(job.date.isNotEmpty)Text(job.date),const SizedBox(height:8),const Text('Requirements are extracted from the published listing and may be incomplete. Verify the full notice before applying.'),TextButton.icon(onPressed:()=>openLink(c,job.url),icon:const Icon(Icons.open_in_new),label:const Text('Read original listing'))])),
    ]),
    bottomNavigationBar:SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(20,8,20,12),child:Column(mainAxisSize:MainAxisSize.min,children:[ElevatedButton.icon(style:ElevatedButton.styleFrom(backgroundColor:primaryColor,foregroundColor:Colors.black,minimumSize:const Size(double.infinity,54),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24))),onPressed:applicationLinks.isEmpty?null:()=>applicationLinks.length==1?openLink(c,applicationLinks.first):showModalBottomSheet<void>(context:c,builder:(sheet)=>SafeArea(child:ListView(shrinkWrap:true,children:[const ListTile(title:Text('Choose an official application portal')),for(final link in applicationLinks)ListTile(leading:Icon(job.sector=='Government'?Icons.account_balance:Icons.business_center),title:Text(Uri.parse(link).host),subtitle:Text(Uri.parse(link).path),onTap:(){Navigator.pop(sheet);openLink(c,link);})]))),icon:Icon(job.sector=='Government'?Icons.account_balance_outlined:Icons.business_center_outlined),label:Text(busy&&applicationLinks.isEmpty?'Finding application link…':applicationLinks.isEmpty?'Direct apply unavailable':'Apply now • official portal')),OutlinedButton.icon(onPressed:()=>remind(c),icon:const Icon(Icons.alarm_add),label:Text(store.reminders.containsKey(job.url)?'Change reminder':'Remind me later')),TextButton(onPressed:(){store.applied[job.url]='Applied';store.update();ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Added to application tracker')));},child:const Text('I have applied • Track application'))]))),
  ));
}
class JobListPage extends StatefulWidget {final bool savedOnly;final String initialQuery,initialSector;const JobListPage({Key? key,this.savedOnly=false,this.initialQuery='',this.initialSector='All' }):super(key:key);@override State<JobListPage> createState()=>_JobListPageState();}
class _JobListPageState extends State<JobListPage>{late String query;String filter='All',sort='Latest';bool personalized=true;late String sector;@override void initState(){super.initState();query=widget.initialQuery;sector=widget.initialSector;personalized=!widget.savedOnly&&widget.initialQuery.isEmpty&&widget.initialSector=='All';}
@override Widget build(BuildContext c)=>AnimatedBuilder(animation:store,builder:(c,_){final list=store.jobs.where((j)=>(!personalized||store.matches(j))&&(!widget.savedOnly||store.saved.contains(j.url))&&(sector=='All'||j.sector==sector)&&(filter=='All'||j.type==filter)&&('${j.title} ${j.summary} ${j.employer} ${j.location} ${j.salary}'.toLowerCase().contains(query.toLowerCase()))).toList();if(sort=='A–Z')list.sort((a,b)=>a.title.compareTo(b.title));else list.sort((a,b){DateTime? date(String v){try{return HttpDate.parse(v);}catch(_){return DateTime.tryParse(v);}}return (date(b.date)??DateTime(1970)).compareTo(date(a.date)??DateTime(1970));});return Scaffold(appBar:AppBar(title:Text(widget.savedOnly?'Saved jobs':'Explore jobs')),body:Column(children:[if(!widget.savedOnly)SwitchListTile(dense:true,title:const Text('Match my preferences'),value:personalized,onChanged:(v)=>setState(()=>personalized=v)),Padding(padding:const EdgeInsets.all(16),child:TextFormField(initialValue:query,onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Job, company, city, salary'))),Padding(padding:const EdgeInsets.symmetric(horizontal:16),child:Row(children:[for(final value in ['All','Government','Private'])Expanded(child:Padding(padding:const EdgeInsets.only(right:4),child:ChoiceChip(label:Text(value,style:TextStyle(fontSize:12,color:sector==value?Colors.black:null)),selected:sector==value,selectedColor:primaryColor,onSelected:(_)=>setState((){sector=value;filter='All';}))))])),SingleChildScrollView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:16),child:Row(children:(sector=='Private'?['All']:['All','Office / IT','Railways','Banking','Defence','Teaching','Other jobs','Admit cards','Results']).map((x)=>Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(label:Text(x,style:filter==x?const TextStyle(color:Colors.black):null),selected:filter==x,selectedColor:primaryColor,onSelected:(_)=>setState(()=>filter=x)))).toList())),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Padding(padding:const EdgeInsets.all(16),child:Text('${list.length} listings')),DropdownButton<String>(value:sort,items:['Latest','A–Z'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(x)=>setState(()=>sort=x!)),IconButton(onPressed:store.refresh,icon:const Icon(Icons.refresh))]),Expanded(child:RefreshIndicator(onRefresh:store.refresh,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:[if(list.isEmpty)const Center(child:Text('No matching listings')), ...list.map((j)=>jobTile(c,j))])))]));});}
class ProfilePage extends StatefulWidget {const ProfilePage({Key? key}):super(key:key);@override State<ProfilePage> createState()=>_ProfilePageState();}
class _ProfilePageState extends State<ProfilePage>{final fields=['Full name','Email','Phone','Date of birth','Category','State','District','Qualification','University / School','Graduation year','Skills','Experience','Preferred roles','Minimum salary','Address'];late Map<String,TextEditingController> controllers;
@override void initState(){super.initState();controllers={for(final k in fields)k:TextEditingController(text:store.profile[k]?.toString()??'')};}
@override void dispose(){for(final c in controllers.values)c.dispose();super.dispose();}
@override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('My profile')),body:ListView(padding:const EdgeInsets.all(20),children:[const CircleAvatar(radius:40,backgroundColor:primaryColor,child:Icon(Icons.person,size:40,color:Colors.black)),const SizedBox(height:16),const Text('Your details stay on this device.',textAlign:TextAlign.center),const SizedBox(height:16),for(final k in fields)Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:controllers[k],keyboardType:k=='Phone'?TextInputType.phone:k=='Email'?TextInputType.emailAddress:TextInputType.text,decoration:InputDecoration(labelText:k,border:OutlineInputBorder(borderRadius:BorderRadius.circular(20))))),action('Edit all preferences',()=>go(c,const CareerSetup(editing:true))),const SizedBox(height:12),action('Save profile',(){store.profile={...store.profile,for(final k in fields)k:controllers[k]!.text.trim()};store.update();ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Profile saved')));})]));}
class ApplicationsPage extends StatelessWidget{const ApplicationsPage({Key? key}):super(key:key);@override Widget build(BuildContext c)=>AnimatedBuilder(animation:store,builder:(c,_)=>Scaffold(appBar:AppBar(title:const Text('Applications')),body:ListView(padding:const EdgeInsets.all(20),children:[if(store.applied.isEmpty)const Text('Open a job and mark it as applied to track it.'),for(final j in store.jobs.where((j)=>store.applied.containsKey(j.url)))section(j.title,Column(children:[DropdownButton<String>(value:store.applied[j.url],isExpanded:true,items:['Applied','Exam scheduled','Interview','Selected','Rejected'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(x){store.applied[j.url]=x!;store.update();}),TextButton(onPressed:()=>openLink(c,j.url),child:const Text('Open notice')),TextButton(onPressed:(){store.applied.remove(j.url);store.update();},child:const Text('Remove tracking'))]))])));}
class ResumePage extends StatelessWidget{const ResumePage({Key? key}):super(key:key);@override Widget build(BuildContext c)=>AnimatedBuilder(animation:store,builder:(c,_)=>Scaffold(appBar:AppBar(title:const Text('Resumes & documents')),body:ListView(padding:const EdgeInsets.all(20),children:[section('Resume builder',Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(store.profile['Full name']?.toString().isNotEmpty==true?store.profile['Full name']:'Complete your profile to generate a resume.'),const SizedBox(height:10),action('Edit resume details',()=>go(c,const CareerSetup(editing:true))),const SizedBox(height:10),action('Check ATS readiness',()=>go(c,const AtsPage())),const SizedBox(height:10),action('Export resume PDF',()async{if((store.profile['Full name']??'').toString().trim().isEmpty){go(c,const PortfolioPage());return;}try{await native.invokeMethod('resume',jsonEncode(profileForResume(store.profile)));}catch(_){ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Unable to export PDF')));}})])),section('Document vault',Column(children:[for(final d in store.documents)ListTile(leading:const Icon(Icons.insert_drive_file_outlined),title:Text(d.split('|').first),onTap:()async{try{await native.invokeMethod('document',d.split('|').last);}catch(_){ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Unable to open document')));}},trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:(){store.documents.remove(d);store.update();})),action('Add document',()async{try{final d=await native.invokeMethod<String>('pick');if(d!=null&&!store.documents.contains(d)){store.documents.add(d);store.update();}}catch(_){ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Unable to select document')));}})]))])));}
class AlertPage extends StatefulWidget {
  const AlertPage({Key? key}):super(key:key);
  @override State<AlertPage> createState()=>_AlertPageState();
}
class _AlertPageState extends State<AlertPage> with WidgetsBindingObserver {
  bool? allowed;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);checkPermission();}
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);super.dispose();}
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed)checkPermission();}
  Future<void> checkPermission() async {
    try{final value=await native.invokeMethod<bool>('notificationsAllowed');if(mounted)setState(()=>allowed=value??false);}catch(_){if(mounted)setState(()=>allowed=false);}
  }
  Future<void> requestPermission() async {
    try{final value=await native.invokeMethod<bool>('requestNotifications');if(mounted)setState(()=>allowed=value??false);}catch(_){if(mounted)setState(()=>allowed=false);}
  }
  Future<void> changeAlerts(bool value) async {
    store.notifications=value;store.update();
    try{await native.invokeMethod('schedule',value);}catch(_){}
    if(value&&allowed==false)await requestPermission();
  }
  @override Widget build(BuildContext c)=>AnimatedBuilder(animation:store,builder:(c,_)=>Scaffold(appBar:AppBar(title:const Text('Notifications')),body:ListView(padding:const EdgeInsets.all(20),children:[
    SwitchListTile(title:const Text('New vacancy alerts'),subtitle:const Text('Automatic background checks when Android permits'),value:store.notifications,onChanged:changeAlerts),
    if(store.notifications&&allowed==false)...[
      section('Android notification permission',Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const Text('Allow Olive to send notifications. If Android permission is off, vacancy updates remain available inside Olive.'),
        const SizedBox(height:12),
        action('Allow notifications',requestPermission),
        TextButton(onPressed:()async{try{await native.invokeMethod('notificationSettings');}catch(_){}},child:const Text('Open Android notification settings')),
      ])),
    ],
    action('Check for new jobs',store.refresh),const SizedBox(height:16),if(store.alerts.isEmpty)const Text('No new alerts yet.'),
    for(final j in store.jobs.where((j)=>store.reminders.containsKey(j.url)))ListTile(leading:const Icon(Icons.alarm),title:Text(j.title),subtitle:Text('Reminder: ${store.reminders[j.url]!.replaceFirst('T',' ').split('.').first}'),onTap:()=>details(c,j),trailing:IconButton(tooltip:'Cancel reminder',icon:const Icon(Icons.close),onPressed:()async{try{await native.invokeMethod('cancelReminder',j.url);store.reminders.remove(j.url);store.update();}catch(_){}})),
    ...store.alerts.map((a)=>ListTile(leading:const Icon(Icons.notifications_none),title:Text(a))),
    TextButton(onPressed:(){store.alerts.clear();store.update();},child:const Text('Clear alerts'))
  ])));
}
class PortalsPage extends StatelessWidget{const PortalsPage({Key? key}):super(key:key);@override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Official portals')),body:ListView(padding:const EdgeInsets.all(20),children:portals.entries.map((e)=>section(e.key,ListTile(title:Text(e.value),trailing:const Icon(Icons.open_in_new),onTap:()=>openLink(c,e.value)))).toList()));}
class PrepPage extends StatelessWidget{const PrepPage({Key? key}):super(key:key);@override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Exam preparation')),body:ListView(padding:const EdgeInsets.all(20),children:[section('Practice',Column(children:[const Text('Practice foundational aptitude questions with instant explanations.'),const SizedBox(height:12),action('Start practice quiz',()=>go(c,const QuizPage()))])),section('Official syllabus & papers',Column(children:[for(final e in portals.entries.take(5))ListTile(title:Text(e.key),subtitle:const Text('Syllabus, notices and official resources'),trailing:const Icon(Icons.open_in_new),onTap:()=>openLink(c,e.value))])),section('Study resources',Column(children:[ListTile(title:const Text('SWAYAM'),subtitle:const Text('Free online learning'),onTap:()=>openLink(c,'https://swayam.gov.in/')),ListTile(title:const Text('NCERT textbooks'),onTap:()=>openLink(c,'https://ncert.nic.in/textbook.php'))]))]));}
class QuizPage extends StatefulWidget{const QuizPage({Key? key}):super(key:key);@override State<QuizPage> createState()=>_QuizPageState();}
class _QuizPageState extends State<QuizPage>{int i=0,score=0;int? selected;final q=[['25% of 240 is?','40','60','80','100','1','240 × 0.25 = 60'],['Which part of a computer executes instructions?','RAM','CPU','SSD','Monitor','1','The CPU executes instructions.'],['Find the next number: 2, 4, 8, 16','18','24','32','36','2','Each term is doubled.'],['What is 3/4 as a percentage?','25%','50%','75%','80%','2','3 ÷ 4 × 100 = 75%.'],['Which is volatile memory?','ROM','SSD','RAM','DVD','2','RAM loses contents when power is removed.']];
@override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Aptitude practice')),body:Padding(padding:const EdgeInsets.all(20),child:i==q.length?Column(children:[Text('Score: $score / ${q.length}',style:const TextStyle(fontSize:30,fontWeight:FontWeight.bold)),action('Try again',()=>setState((){i=0;score=0;selected=null;}))]):ListView(children:[LinearProgressIndicator(value:i/q.length,color:primaryColor),const SizedBox(height:24),Text(q[i][0],style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),for(var n=0;n<4;n++)RadioListTile<int>(value:n,groupValue:selected,title:Text(q[i][n+1]),onChanged:selected==null?(v)=>setState((){selected=v;if(v==int.parse(q[i][5]))score++;}):null),if(selected!=null)...[Text(q[i][6]),const SizedBox(height:12),action('Next',()=>setState((){i++;selected=null;}))]])));}
