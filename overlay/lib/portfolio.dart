import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'constants.dart';
import 'brand.dart';
import 'sathi.dart';
import 'setup.dart';
import 'career_profile.dart';

class PortfolioItem {
  final String id,kind,title,description,link,tags,date;
  const PortfolioItem({required this.id,required this.kind,required this.title,this.description='',this.link='',this.tags='',this.date=''});
  factory PortfolioItem.from(Map raw)=>PortfolioItem(id:(raw['id']??'').toString(),kind:(raw['kind']??'Project').toString(),title:(raw['title']??'').toString(),description:(raw['description']??'').toString(),link:(raw['link']??'').toString(),tags:(raw['tags']??'').toString(),date:(raw['date']??'').toString());
  Map<String,String> toJson()=>{'id':id,'kind':kind,'title':title,'description':description,'link':link,'tags':tags,'date':date};
}
List<PortfolioItem> portfolioItems(Map<String,dynamic> profile){
  final data=profile['Portfolio items'];
  if(data is! List)return [];
  return data.whereType<Map>().map(PortfolioItem.from).where((i)=>i.id.isNotEmpty&&i.title.isNotEmpty).toList();
}
/// Preserve imported resume text and append distinct user-authored portfolio entries.
Map<String,dynamic> profileForResume(Map<String,dynamic> profile) {
  final copy=Map<String,dynamic>.of(profile);
  for(final kind in ['Project','Achievement']){
    final k=kind=='Project'?'Projects':'Achievements';
    final manual=portfolioItems(profile).where((i)=>i.kind==kind).map((i)=>[i.title,i.description,i.tags,i.date,i.link].where((s)=>s.trim().isNotEmpty).join(' — '));
    copy[k]=[profile[k]?.toString()??'',...manual].where((s)=>s.trim().isNotEmpty).toSet().join('\n');
  }
  return copy;
}
/// Share only career content, never private contact, reservation or DOB.
String portfolioShareText(Map<String,dynamic> profile){
  final name=(profile['Full name']??'Olive portfolio').toString();
  return [name,if((profile['Summary']??'').toString().trim().isNotEmpty)profile['Summary'].toString(),for(final item in portfolioItems(profile))[
    '${item.kind}: ${item.title}',item.description,item.tags,item.date,item.link
  ].where((v)=>v.trim().isNotEmpty).join('\n')].join('\n\n');
}
class PortfolioPage extends StatefulWidget {
  const PortfolioPage({super.key});
  @override State<PortfolioPage> createState()=>_PortfolioPageState();
}
class _PortfolioPageState extends State<PortfolioPage>{
  String selected='All';
  String value(String k)=>(store.profile[k]??'').toString();
  Future<void> editItem({PortfolioItem? item,String kind='Project',String initialDescription='',String initialTitle='',String initialDate=''}) async{
    final next=await Navigator.push<PortfolioItem>(context,MaterialPageRoute(builder:(_)=>PortfolioEditor(item:item,kind:item?.kind??kind,initialDescription:initialDescription,initialTitle:initialTitle,initialDate:initialDate)));
    if(next==null||!mounted)return;
    final all=portfolioItems(store.profile);
    final i=all.indexWhere((v)=>v.id==next.id);
    if(i>=0){all[i]=next;}else{all.insert(0,next);}
    store.profile['Portfolio items']=all.map((x)=>x.toJson()).toList();
    // Keep project/achievement content available for the existing resume and ATS features.
    store.update();
  }
  Future<void> remove(PortfolioItem item) async{
    final yes=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Remove this item?'),content:Text(item.title),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Remove'))]));
    if(yes!=true||!mounted)return;
    store.profile['Portfolio items']=portfolioItems(store.profile).where((v)=>v.id!=item.id).map((v)=>v.toJson()).toList();store.update();
  }
  Widget tile(PortfolioItem item)=>Container(margin:const EdgeInsets.only(bottom:13),padding:const EdgeInsets.all(18),decoration:BoxDecoration(border:Border.all(color:Theme.of(context).dividerColor),borderRadius:BorderRadius.circular(24),color:oliveSurface(context)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[CircleAvatar(backgroundColor:primaryColor,foregroundColor:Colors.black,child:Icon(item.kind=='Project'?Icons.code:Icons.emoji_events_outlined)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(item.kind.toUpperCase(),style:const TextStyle(fontSize:10,fontWeight:FontWeight.w700,letterSpacing:1.2)),Text(item.title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold))])),PopupMenuButton<String>(onSelected:(v){if(v=='edit'){editItem(item:item);}else{remove(item);}},itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Edit')),PopupMenuItem(value:'remove',child:Text('Remove'))])]),
    if(item.date.isNotEmpty)Padding(padding:const EdgeInsets.only(top:10),child:Text(item.date,style:const TextStyle(fontSize:12))),
    if(item.description.isNotEmpty)Padding(padding:const EdgeInsets.only(top:12),child:Text(item.description,style:const TextStyle(height:1.45))),
    if(item.tags.isNotEmpty)Padding(padding:const EdgeInsets.only(top:10),child:Wrap(spacing:6,runSpacing:5,children:item.tags.split(',').map((x)=>x.trim()).where((x)=>x.isNotEmpty).map((x)=>Chip(label:Text(x,style:const TextStyle(fontSize:11)))).toList())),
    if(item.link.isNotEmpty)TextButton.icon(onPressed:()=>openLink(context,item.link),icon:const Icon(Icons.open_in_new),label:const Text('View project / evidence')),
  ]));
  @override Widget build(BuildContext c)=>AnimatedBuilder(animation:store,builder:(c,_){
    final all=portfolioItems(store.profile);
    final visible=all.where((i)=>selected=='All'||i.kind==selected).toList();
    final name=value('Full name').trim();final initials=name.isEmpty?'O':name.split(RegExp(r'\s+')).take(2).map((s)=>s[0].toUpperCase()).join();
    return Scaffold(appBar:AppBar(title:const Text('My portfolio'),actions:[IconButton(tooltip:'Share career portfolio',icon:const Icon(Icons.share_outlined),onPressed:()async{try{await native.invokeMethod('sharePortfolio',portfolioShareText(store.profile));}catch(_){await Clipboard.setData(ClipboardData(text:portfolioShareText(store.profile)));if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('Portfolio copied')));}})]),
      body:ListView(padding:const EdgeInsets.fromLTRB(20,8,20,24),children:[
        Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(color:primaryColor,borderRadius:BorderRadius.circular(30)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[CircleAvatar(radius:32,backgroundColor:Colors.black,foregroundColor:primaryColor,child:Text(initials,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:22))),const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(name.isEmpty?'Your career portfolio':name,style:const TextStyle(color:Colors.black,fontWeight:FontWeight.w800,fontSize:24)),Text([value('Professional title'),value('Career stage'),value('State')].where((t)=>t.isNotEmpty).join(' • '),style:const TextStyle(color:Colors.black87))]))]),
          const SizedBox(height:16),Text(value('Summary').isEmpty?'Show your work, skills and achievements — in one place.':value('Summary'),style:const TextStyle(color:Colors.black,height:1.45)),
          const SizedBox(height:18),Row(children:[Expanded(child:Text('${all.where((i)=>i.kind=='Project').length} projects',style:const TextStyle(color:Colors.black,fontWeight:FontWeight.bold))),Expanded(child:Text('${all.where((i)=>i.kind=='Achievement').length} achievements',style:const TextStyle(color:Colors.black,fontWeight:FontWeight.bold)))]),
          const SizedBox(height:12),OutlinedButton.icon(style:OutlinedButton.styleFrom(foregroundColor:Colors.black,side:const BorderSide(color:Colors.black)),onPressed:()=>go(c,const CareerSetup(editing:true)),icon:const Icon(Icons.edit_outlined),label:const Text('Edit career profile')),
        ])),
        const SizedBox(height:18),
        section('Your work',Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Row(children:[Expanded(child:action('Add project',()=>editItem(kind:'Project'))),const SizedBox(width:8),Expanded(child:OutlinedButton(onPressed:()=>editItem(kind:'Achievement'),style:OutlinedButton.styleFrom(minimumSize:const Size(0,54)),child:const Text('Add achievement')))]),
          const SizedBox(height:12),Wrap(spacing:8,children:[for(final f in ['All','Project','Achievement'])ChoiceChip(label:Text(f=='All'?'All work':f=='Project'?'Projects':'Achievements',style:TextStyle(color:selected==f?Colors.black:null)),selected:selected==f,selectedColor:primaryColor,onSelected:(_)=>setState(()=>selected=f))]),
        ])),
        if(visible.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('Nothing to show here yet. Add your own work or turn imported resume details into portfolio items.')),
        ...visible.map(tile),
        if(value('Projects').trim().isNotEmpty||value('Achievements').trim().isNotEmpty)section('From your resume',Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          if(value('Projects').trim().isNotEmpty)...[
            if(resumeProjectEntries(value('Projects')).isEmpty)...[Text(value('Projects')),TextButton.icon(onPressed:()=>editItem(kind:'Project',initialDescription:value('Projects')),icon:const Icon(Icons.add),label:const Text('Create project from resume'))]
            else for(final item in resumeProjectEntries(value('Projects')))ListTile(
              contentPadding:EdgeInsets.zero,title:Text(item['title']!),subtitle:Text([item['date']!,item['description']!].where((s)=>s.isNotEmpty).join('\n')),
              trailing:IconButton(tooltip:'Add project to portfolio',icon:const Icon(Icons.add_circle_outline),onPressed:()=>editItem(kind:'Project',initialTitle:item['title']!,initialDescription:item['description']!,initialDate:item['date']!))),
          ],
          if(value('Achievements').trim().isNotEmpty)...[Text(value('Achievements')),TextButton.icon(onPressed:()=>editItem(kind:'Achievement',initialDescription:value('Achievements')),icon:const Icon(Icons.add),label:const Text('Create achievement from resume'))],
        ])),
        for(final e in {'Qualification':'Education','Experience':'Experience','Skills':'Skills','Certifications':'Certifications','Languages':'Languages','Interests':'Interests','Professional links':'Professional links'}.entries)if(value(e.key).trim().isNotEmpty)section(e.value,Text(value(e.key))), 
        section('Private details',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Only stored on this device. Contact details and eligibility information are not included when sharing the career portfolio.'),const SizedBox(height:12),for(final k in ['Email','Phone','Date of birth','Category','District','Domicile state'])if(value(k).isNotEmpty)Padding(padding:const EdgeInsets.only(bottom:8),child:Text('$k: ${value(k)}')),TextButton(onPressed:()=>go(c,const CareerSetup(editing:true)),child:const Text('Edit profile & preferences'))])),
      ]));
  });
}
class PortfolioEditor extends StatefulWidget{
  final PortfolioItem? item;final String kind,initialDescription,initialTitle,initialDate;
  const PortfolioEditor({super.key,this.item,required this.kind,this.initialDescription='',this.initialTitle='',this.initialDate=''});
  @override State<PortfolioEditor> createState()=>_PortfolioEditorState();
}
class _PortfolioEditorState extends State<PortfolioEditor>{
  final form=GlobalKey<FormState>();
  late final TextEditingController title,description,link,tags,date;
  @override void initState(){super.initState();title=TextEditingController(text:widget.item?.title??widget.initialTitle);description=TextEditingController(text:widget.item?.description??widget.initialDescription);link=TextEditingController(text:widget.item?.link??'');tags=TextEditingController(text:widget.item?.tags??'');date=TextEditingController(text:widget.item?.date??widget.initialDate);}
  @override void dispose(){for(final c in [title,description,link,tags,date])c.dispose();super.dispose();}
  Widget field(TextEditingController c,String label,{int lines=1,String? Function(String?)? validator,TextInputType? keyboard})=>Padding(padding:const EdgeInsets.only(bottom:15),child:TextFormField(controller:c,maxLines:lines,validator:validator,keyboardType:keyboard,decoration:InputDecoration(labelText:label,border:OutlineInputBorder(borderRadius:BorderRadius.circular(18)))));
  @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:Text(widget.item==null?'Add ${widget.kind.toLowerCase()}':'Edit ${widget.kind.toLowerCase()}')),body:Form(key:form,child:ListView(padding:const EdgeInsets.all(20),children:[
    field(title,'Title',validator:(v)=>v==null||v.trim().isEmpty?'Enter a title':null),field(description,'Description / impact',lines:5),field(tags,'Skills or tags (comma separated)'),field(date,'Date or period (optional)'),field(link,'Project, certificate or evidence URL',keyboard:TextInputType.url,validator:(v){if(v==null||v.trim().isEmpty)return null;final uri=Uri.tryParse(v.trim());return uri!=null&&uri.scheme=='https'&&uri.host.isNotEmpty&&uri.userInfo.isEmpty?null:'Use a valid https:// link';}),
    action('Save to portfolio',(){if(!form.currentState!.validate())return;Navigator.pop(c,PortfolioItem(id:widget.item?.id??DateTime.now().microsecondsSinceEpoch.toString(),kind:widget.item?.kind??widget.kind,title:title.text.trim(),description:description.text.trim(),link:link.text.trim(),tags:tags.text.trim(),date:date.text.trim()));})
  ])));
}
