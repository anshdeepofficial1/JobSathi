import 'package:flutter/material.dart';
import 'brand.dart';
import 'constants.dart';
import 'career_profile.dart';
import 'portfolio.dart';
import 'sathi.dart';

class CareerSetup extends StatefulWidget {
  final bool editing;
  const CareerSetup({super.key,this.editing=false});
  @override State<CareerSetup> createState()=>_CareerSetupState();
}
class _CareerSetupState extends State<CareerSetup>{
  late final Map<String,dynamic> data;
  final controls=<String,TextEditingController>{};
  int step=0;
  bool importing=false,imported=false,alerts=true;
  String? message;
  @override void initState(){super.initState();data=Map.of(store.profile);alerts=store.notifications;imported=data['Resume imported']==true;if(widget.editing){step=1;}else{step=(data['Setup step'] is int?data['Setup step'] as int:0).clamp(0,6).toInt();imported=data['Resume imported']==true;}}
  @override void dispose(){for(final c in controls.values)c.dispose();super.dispose();}
  String val(String k)=>data[k]?.toString()??'';
  void set(String k,String v){data[k]=v;}
  Widget field(String k,{String? label,TextInputType? keyboard,int lines=1})=>Padding(padding:const EdgeInsets.only(bottom:13),child:TextField(controller:controls.putIfAbsent(k,()=>TextEditingController(text:val(k))),onChanged:(v)=>set(k,v),keyboardType:keyboard,maxLines:lines,decoration:InputDecoration(labelText:label??k,border:OutlineInputBorder(borderRadius:BorderRadius.circular(17)))));
  Widget options(String k,List<String> values,{String? fallback})=>Wrap(spacing:8,runSpacing:6,children:[for(final v in values)ChoiceChip(label:Text(v,style:TextStyle(color:(val(k).isEmpty?fallback:val(k))==v?Colors.black:null)),selected:(val(k).isEmpty?fallback:val(k))==v,selectedColor:primaryColor,onSelected:(_)=>setState(()=>set(k,v)))]);
  Future<void> saveStep(int next) async {setState(()=>step=next);if(!widget.editing){data['Setup step']=next;store.profile=Map.of(data);await store.persist();}}
  Future<void> loadResume() async {
    setState((){importing=true;message=null;});
    try{
      final result=await native.invokeMethod<Map<dynamic,dynamic>>('importResume');
      if(result==null)return;
      final text=result['text']?.toString()??'';
      final extracted=extractResume(text);
      if(!mounted)return;
      if(extracted.isEmpty){setState(()=>message='No readable profile details found. Try a text-based PDF, DOCX or TXT file, or enter information manually.');return;}
      for(final e in extracted.entries){data[e.key]=e.value;controls[e.key]?.text=e.value;}
      imported=true;data['Resume imported']=true;
      final doc=result['document']?.toString();if(doc!=null&&!store.documents.contains(doc))store.documents.add(doc);
      await saveStep(1);
    }catch(e){if(mounted)setState(()=>message='Could not read the resume. Try a text-based PDF, DOCX or TXT file.');}
    finally{if(mounted)setState(()=>importing=false);}
  }
  Future<void> finish() async {
    if(val('Full name').trim().isEmpty){setState((){step=1;message='Please enter your name.';});return;}
    data['Career sector']=val('Career sector').isEmpty?'Both':val('Career sector');
    data['Workplace']=val('Workplace').isEmpty?'Any':val('Workplace');
    data['Employment type']=val('Employment type').isEmpty?'Any':val('Employment type');
    data['Setup complete']=true;data.remove('Setup step');store.profile=Map.of(data);store.notifications=alerts;
    try{await store.persist();await native.invokeMethod('schedule',alerts);if(alerts)await native.invokeMethod('requestNotifications');}catch(_){}
    store.update();
    if(!widget.editing)store.refresh();
    if(!mounted)return;
    if(widget.editing){Navigator.pop(context);return;}
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder:(_)=>const SathiHome()),(_)=>false);
  }
  Widget title(String t,String d)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:29,height:1.15)),const SizedBox(height:8),Text(d,style:const TextStyle(fontSize:14,height:1.5)),const SizedBox(height:24)]);
  Widget choice(IconData icon,String t,String sub,VoidCallback? tap)=>Card(elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22),side:BorderSide(color:Theme.of(context).dividerColor)),child:ListTile(contentPadding:const EdgeInsets.all(16),leading:CircleAvatar(backgroundColor:primaryColor,foregroundColor:Colors.black,child:Icon(icon)),title:Text(t,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text(sub),trailing:const Icon(Icons.chevron_right),onTap:tap));
  List<Widget> content(){
    switch(step){
      case 0:return [title('Already have a resume?','Olive can read your existing CV and fill in the details for you.'),choice(Icons.upload_file,'Yes, import my resume','Choose a PDF, DOCX or TXT from your device or Drive.',importing?null:loadResume),choice(Icons.edit_note,'No, set up manually','Enter the basics once. You can create a resume later.',importing?null:(){imported=false;data['Resume imported']=false;saveStep(1);}),if(importing)const LinearProgressIndicator(),const SizedBox(height:12),const Text('Your profile stays on this device. Gmail attachments can be saved and selected in the file picker.')];
      case 1:return [title(imported?'Review your imported details':'Let’s get to know you',imported?'Check the extracted information and correct anything that is missing or inaccurate.':'Add your basic information. Contact details are optional.'),field('Full name'),field('Professional title',label:'Professional title / headline'),field('Email',keyboard:TextInputType.emailAddress),field('Phone',keyboard:TextInputType.phone),field('Date of birth',label:'Date of birth (optional, YYYY-MM-DD)'),field('State'),field('District'),const Text('Reservation category (optional, government jobs)'),options('Category',['General','SC','ST','OBC','EWS','Prefer not to say']),const SizedBox(height:12),field('Domicile state'),field('Address',label:'Address (optional)'),field('Nationality',label:'Nationality (optional)'),field('Qualification',label:'Qualifications / education',lines:3),field('University / School'),field('Graduation year',keyboard:TextInputType.number)];
      case 2:return [title('Your professional profile','Review or add your experience, skills and achievements. Leave non-applicable fields blank.'),options('Career stage',['Student','Fresher','Experienced','Career break']),const SizedBox(height:12),field('Experience',label:'Experience / internships',lines:3),field('Skills',label:'Skills (comma separated)',lines:3),field('Projects',lines:3),field('Certifications',lines:2),field('Languages'),field('Achievements',lines:2),field('Summary',lines:3),field('Professional links',lines:3),field('Interests',lines:2)];
      case 3:return [title('What jobs are you looking for?','We’ll personalize your home feed using these preferences.'),const Text('Career type',style:TextStyle(fontWeight:FontWeight.bold)),options('Career sector',['Government','Private','Both'],fallback:'Both'),const SizedBox(height:18),const Text('Preferred job categories',style:TextStyle(fontWeight:FontWeight.bold)),Wrap(spacing:7,runSpacing:5,children:[for(final r in roleKeywords.keys)FilterChip(label:Text(r,style:TextStyle(color:terms(val('Preferred roles')).contains(r.toLowerCase())?Colors.black:null)),selected:terms(val('Preferred roles')).contains(r.toLowerCase()),selectedColor:primaryColor,onSelected:(checked){final current=val('Preferred roles').split(',').map((s)=>s.trim()).where((s)=>s.isNotEmpty).toList();if(checked){current.add(r);}else{current.removeWhere((v)=>v.toLowerCase()==r.toLowerCase());}setState((){data['Preferred roles']=current.join(', ');controls['Preferred roles']?.text=val('Preferred roles');});})]),const SizedBox(height:14),field('Preferred roles',label:'Specific job roles (comma separated)'),const Text('Leave roles blank to see all categories.')];
      case 4:return [title('Your ideal work','Choose the conditions that matter to you.'),field('Preferred locations',label:'Preferred cities / states (blank = anywhere)'),field('Minimum salary',label:'Minimum monthly salary in ₹',keyboard:TextInputType.number),const Text('Employment type'),options('Employment type',['Any','Full-time','Part-time','Contract','Internship'],fallback:'Any'),const SizedBox(height:18),const Text('Workplace'),options('Workplace',['Any','Remote','Hybrid','On-site'],fallback:'Any'),if(val('Career sector')!='Private')... [const SizedBox(height:18),field('Target exams',label:'Target exams (optional)')]];
      case 5:return [title('Make Olive yours','Never miss an opportunity. You can change these anytime.'),SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('New matching job alerts'),subtitle:const Text('Allow notifications on this device'),value:alerts,onChanged:(v)=>setState(()=>alerts=v)),const SizedBox(height:12),const Text('Appearance',style:TextStyle(fontWeight:FontWeight.bold)),ValueListenableBuilder<ThemeMode>(valueListenable:appearance,builder:(_,mode,__)=>Wrap(spacing:8,children:[for(final item in ThemeMode.values)ChoiceChip(label:Text(item==ThemeMode.system?'Auto':item==ThemeMode.light?'Light':'Dark',style:TextStyle(color:mode==item?Colors.black:null)),selected:mode==item,selectedColor:primaryColor,onSelected:(_)=>setAppearance(item))])),const SizedBox(height:22),title('Olive Premium','Explore the future of your career toolkit.'),const PremiumOffer()];
      default:return [title('You’re ready to go.','Review your profile and preferences before entering Olive.'),for(final e in data.entries.where((e)=>e.value is String&&e.value.toString().trim().isNotEmpty))ListTile(contentPadding:EdgeInsets.zero,title:Text(e.key,style:const TextStyle(fontSize:12)),subtitle:Text(e.value.toString()),trailing:IconButton(tooltip:'Edit ${e.key}',icon:const Icon(Icons.edit_outlined),onPressed:()=>setState(()=>step=['Preferred roles','Career sector'].contains(e.key)?3:['Preferred locations','Minimum salary','Workplace','Employment type','Target exams'].contains(e.key)?4:['Skills','Experience','Projects','Certifications','Languages','Achievements','Summary','Professional links','Interests','Career stage'].contains(e.key)?2:1))),const Text('Your profile is stored locally. Olive does not send your resume to employers automatically.')];
    }
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(leading:step==0?null:IconButton(icon:const Icon(Icons.arrow_back),onPressed:()=>saveStep(step-1)),title:const OliveWordmark(width:88),actions:[Padding(padding:const EdgeInsets.all(16),child:Text('${step+1} / 7'))]),body:SafeArea(child:Column(children:[LinearProgressIndicator(value:(step+1)/7,color:byjusColor),Expanded(child:ListView(key:ValueKey(step),padding:const EdgeInsets.all(22),children:[...content(),if(message!=null)Padding(padding:const EdgeInsets.only(top:12),child:Text(message!,style:TextStyle(color:Theme.of(context).colorScheme.error)))])),if(step>0)Padding(padding:const EdgeInsets.fromLTRB(20,8,20,14),child:action(step==6?'Explore my jobs':'Continue',()async{if(step==1&&val('Full name').trim().isEmpty){setState(()=>message='Please enter your name.');return;}message=null;if(step==6){await finish();}else{await saveStep(step+1);}}))])));
}
class PremiumOffer extends StatelessWidget{
  const PremiumOffer({super.key});
  @override Widget build(BuildContext c)=>Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:primaryColor,borderRadius:BorderRadius.circular(24)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('OLIVE PREMIUM  ✦',style:TextStyle(color:Colors.black,fontWeight:FontWeight.w800,letterSpacing:1.2)),const SizedBox(height:10),const Text('₹300 / month',style:TextStyle(color:Colors.black,fontSize:29,fontWeight:FontWeight.bold)),const SizedBox(height:10),const Text('Free: personalized jobs, apply links, reminders, resume builder and basic ATS checklist.',style:TextStyle(color:Colors.black)),const SizedBox(height:10),const Text('Planned Premium: job-specific resume optimization, advanced matching and priority career insights.',style:TextStyle(color:Colors.black)),const SizedBox(height:12),const Text('Subscriptions are not available in this version. No payment will be collected.',style:TextStyle(color:Colors.black87,fontSize:12)),const SizedBox(height:8),OutlinedButton.icon(onPressed:()=>go(c,const AtsPage()),icon:const Icon(Icons.fact_check_outlined,color:Colors.black),label:const Text('Try the free resume check',style:TextStyle(color:Colors.black)))]));
}
class PremiumPage extends StatelessWidget{const PremiumPage({super.key});@override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Olive Premium')),body:const SingleChildScrollView(padding:EdgeInsets.all(20),child:PremiumOffer()));}
class AtsPage extends StatefulWidget{const AtsPage({super.key});@override State<AtsPage> createState()=>_AtsPageState();}
class _AtsPageState extends State<AtsPage>{
  String keywords='';
  @override Widget build(BuildContext c){final a=assessResume(profileForResume(store.profile),keywords);return Scaffold(appBar:AppBar(title:const Text('Resume & ATS check')),body:ListView(padding:const EdgeInsets.all(20),children:[Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(color:primaryColor,borderRadius:BorderRadius.circular(26)),child:Column(children:[const Text('Resume readiness',style:TextStyle(color:Colors.black,fontWeight:FontWeight.bold)),Text('${a.score}/100',style:const TextStyle(color:Colors.black,fontSize:48,fontWeight:FontWeight.w800)),const Text('Olive’s local checklist estimate — not an employer ATS result.',textAlign:TextAlign.center,style:TextStyle(color:Colors.black87))])),const SizedBox(height:16),section('Profile checks',Column(children:[for(final e in a.checks.entries)ListTile(leading:Icon(e.value?Icons.check_circle_outline:Icons.info_outline,color:e.value?Colors.green:Colors.orange),title:Text(e.key),subtitle:Text(e.value?'Present':'Consider adding if applicable'))])),section('Job keyword check',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[TextField(maxLines:3,onChanged:(v)=>setState(()=>keywords=v),decoration:const InputDecoration(labelText:'Paste relevant job keywords (comma separated)')),const SizedBox(height:12),Text('Matched: ${a.matched.isEmpty?'None':a.matched.join(', ')}'),Text('Missing: ${a.missing.isEmpty?'None':a.missing.join(', ')}'),const Text('Only add skills you actually have.')])) ,action('Edit resume profile',()async{await Navigator.push(c,MaterialPageRoute(builder:(_)=>const CareerSetup(editing:true)));if(mounted)setState((){});})]));}
}
