import 'package:html/parser.dart' as html;
import 'package:html/dom.dart';

/// Only the listing's recruitment content, not sidebar advertisements or site menus.
Element noticeContent(String raw) {
  final doc=html.parse(raw);
  for(final node in doc.querySelectorAll('script, style, nav, header, footer, aside, .sidebar, .advertisement, .adsbygoogle, .comments, .related-posts, .social-share')){node.remove();}
  return doc.querySelector('.entry-content, .post-content, .post-body, .article-content') ??
    doc.querySelector('article') ?? doc.querySelector('main') ?? doc.body ?? Element.tag('div');
}
String tidy(String value)=>value.replaceAll(RegExp(r'[\u00a0\t ]+'),' ').trim();
List<String> noticeLines(String raw){
  if(!RegExp(r'<[a-zA-Z!/][^>]*>').hasMatch(raw))return raw.split(RegExp(r'\r?\n')).map(tidy).where((s)=>s.isNotEmpty).toList();
  final root=noticeContent(raw);
  final output=<String>[];
  final buffer=StringBuffer();
  void flush(){final line=tidy(buffer.toString());if(line.isNotEmpty)output.add(line);buffer.clear();}
  const blocks={'p','div','li','h1','h2','h3','h4','h5','h6','tr','section','article','ul','ol','table','blockquote'};
  void walk(Node n){
    if(n is Text){buffer.write(n.text.replaceAll(RegExp(r'\s+'),' '));return;}
    if(n is Element){
      final tag=n.localName;
      if(tag=='br'){flush();return;}
      if(tag=='tr'){
        flush();
        final cells=n.children.where((e)=>e.localName=='td'||e.localName=='th').map((e)=>tidy(e.text.replaceAll(RegExp(r'\s+'),' '))).where((s)=>s.isNotEmpty).toList();
        if(cells.isNotEmpty){output.add(cells.join(': '));return;}
      }
      if(blocks.contains(tag))flush();
      for(final c in n.nodes)walk(c);
      if(blocks.contains(tag))flush();
    }
  }
  walk(root);flush();return output;
}
final _headings=<String,RegExp>{
 'Salary':RegExp(r'^(?:salary|pay scale|pay level|pay band|monthly pay|remuneration|stipend|compensation|emoluments|pay and allowances|salary details|pay details)(?:\s*\([^)]*\))?(?:\s+details)?\s*[:–-]?\s*(.*)$',caseSensitive:false),
 'Application fee':RegExp(r'^(?:application (?:fee|fees|charges)|exam(?:ination)? fees?|registration fees?|fee details|fees?)(?:\s*\([^)]*\))?\s*[:–-]?\s*(.*)$',caseSensitive:false),
 'Service bond':RegExp(r'^(?:service bond|employment bond|bond period|bond requirement|bond amount|bond agreement|bond|service agreement)(?:\s*\([^)]*\))?\s*[:–-]?\s*(.*)$',caseSensitive:false),
 'Age requirement':RegExp(r'^(?:age limit|age requirement|age criteria|age relaxation|minimum age|maximum age)(?:\s*\([^)]*\))?\s*[:–-]?\s*(.*)$',caseSensitive:false),
 'Qualification':RegExp(r'^(?:educational qualifications?|qualifications?|eligibility criteria|education)(?:\s*\([^)]*\))?\s*[:–-]?\s*(.*)$',caseSensitive:false),
 'Experience':RegExp(r'^(?:experience(?: required)?|work experience)\s*[:–-]?\s*(.*)$',caseSensitive:false),
 'Deadline':RegExp(r'^(?:last date(?: (?:for|to) (?:apply|application|submission|online application))?|application deadline|closing date|last date for online application)\s*[:–-]?\s*(.*)$',caseSensitive:false),
 'Exam date':RegExp(r'^(?:exam(?:ination)? date|date of (?:the )?exam(?:ination)?|written test date)\s*[:–-]?\s*(.*)$',caseSensitive:false),
 'Vacancies':RegExp(r'^(?:total vacancies|total posts|number of vacancies|vacancies)\s*[:–-]?\s*(.*)$',caseSensitive:false),
 'Selection process':RegExp(r'^(?:selection process|selection procedure|recruitment process)\s*[:–-]?\s*(.*)$',caseSensitive:false),
 'Benefits':RegExp(r'^(?:benefits|perks)\s*[:–-]?\s*(.*)$',caseSensitive:false),
};
Map<String,String> structuredRequirements(String raw){
  final lines=noticeLines(raw);
  final result=<String,String>{};
  String? active;int remaining=0;
  void add(String name,String value){final v=tidy(value);if(v.isEmpty||v.length>650)return;final old=result[name];if(old==null){result[name]=v;}else if(!old.split('\n').contains(v)&&old.length+v.length<1000){result[name]='$old\n$v';}}
  bool categoryLine(String s)=>RegExp(r'\b(?:SC|ST|OBC|EWS|UR|PwBD|PWD|General|Scheduled Caste|Scheduled Tribe|female|women|all candidates|ex.servicemen)\b',caseSensitive:false).hasMatch(s);
  bool feeValue(String s)=>RegExp(r'₹|\b(?:Rs\.?|INR|Nil|NIL|exempt(?:ed|ion)?|no fee|free|not applicable|waived|zero)\b|(?:^|:)\s*\d[\d,]*\s*/?-?\s*$',caseSensitive:false).hasMatch(s);
  for(final line in lines){
    bool heading=false;
    if(RegExp(r'^(?:important (?:links|dates)|how to apply|apply online|official (?:notification|website)|notification|advertisement|overview|instructions|about|related posts|job description|vacancy details|table of contents)\b',caseSensitive:false).hasMatch(line)){
      active=null;remaining=0;
    }
    for(final e in _headings.entries){
      final m=e.value.firstMatch(line);
      if(m!=null){
        active=e.key;remaining= e.key=='Application fee'?8:3;
        final value=m.group(1)!.trim();
        if(value.isNotEmpty){add(e.key,value);if(e.key=='Application fee'&&categoryLine(value)&&feeValue(value)&&RegExp(r'\b(?:SC|Scheduled Caste)\b',caseSensitive:false).hasMatch(value)){final sc=value.split(RegExp(r';|\s*\|\s*')).where((v)=>RegExp(r'\b(?:SC|Scheduled Caste)\b',caseSensitive:false).hasMatch(v)).join('; ');add('SC application fee',sc);}}
        heading=true;break;
      }
    }
    if(heading)continue;
    if(RegExp(r'^(?:SC(?:/ST)?|Scheduled Caste)(?: candidates?)?\s+(?:application )?fees?\b|^(?:application )?fees?\s+for\s+(?:SC|Scheduled Caste)\b',caseSensitive:false).hasMatch(line)&&feeValue(line)){add('Application fee',line);add('SC application fee',line);continue;}
    if(active=='Age requirement'&&RegExp(r'\b(?:SC|Scheduled Caste)\b',caseSensitive:false).hasMatch(line)&&RegExp(r'\b(?:relaxation|years?)\b',caseSensitive:false).hasMatch(line)){add('SC age relaxation',line);}

    if(active=='Application fee'&&remaining>0){
      if(categoryLine(line)&&feeValue(line)){
        add('Application fee',line);
        if(RegExp(r'\b(?:SC|Scheduled Caste)\b',caseSensitive:false).hasMatch(line))add('SC application fee',line);
        remaining--;continue;
      }
      if(!categoryLine(line)&&feeValue(line)&&line.length<100){add('Application fee',line);remaining--;continue;}
      active=null;remaining=0;
    }else if(active!=null&&remaining>0){
      final isValue=active=='Salary'?RegExp(r'₹|\b(?:Rs\.?|INR|Level|LPA|per month|per annum)\b|^\d',caseSensitive:false).hasMatch(line):
        active=='Service bond'?RegExp(r'\bbond\b|\byears?\b|₹|\b(?:nil|none|not applicable|not required|no bond)\b',caseSensitive:false).hasMatch(line):
        active=='Age requirement'?RegExp(r'\byears?\b|\b(?:SC|ST|OBC|relaxation)\b|^\d',caseSensitive:false).hasMatch(line):
        !result.containsKey(active)&&line.length<350;
      if(isValue){add(active,line);remaining--;continue;}
      active=null;remaining=0;
    }
    // Explicit statements in ordinary paragraphs (never infer absence from silence).
    if(RegExp(r'\b(?:no (?:service |employment )?bond|(?:service |employment )?bond (?:is )?not required)\b',caseSensitive:false).hasMatch(line))add('Service bond',line);
  }
  return result;
}
bool _hostMatches(String host,String domain)=>host==domain||host.endsWith('.$domain');
bool isListingSource(String host)=>const ['freejobalert.com','indgovtjobs.in','sarkariresult.com','freshersnow.com','rojgarresult.com','employmentnews.gov.in','naukri.com','indeed.com','linkedin.com','jobrapido.com','shine.com'].any((d)=>_hostMatches(host,d));
bool isOfficialHost(String host,{required bool government,String employerDomain='' }){
  host=host.toLowerCase();
  if(isListingSource(host))return false;
  if(employerDomain.isNotEmpty&&_hostMatches(host,employerDomain.toLowerCase()))return true;
  if(government)return host.endsWith('.gov.in')||host.endsWith('.nic.in')||const ['ibps.in','sbi.co.in','rbi.org.in','aiims.edu'].any((d)=>_hostMatches(host,d));
  return const ['jobs.lever.co','boards.greenhouse.io','job-boards.greenhouse.io','jobs.ashbyhq.com','myworkdayjobs.com','smartrecruiters.com'].any((d)=>_hostMatches(host,d));
}
bool isDirectApplication(String url,{required bool government,String employerDomain='',bool explicit=false}){
  final u=Uri.tryParse(url);
  if(u==null||u.scheme!='https'||u.userInfo.isNotEmpty||!isOfficialHost(u.host,government:government,employerDomain:employerDomain))return false;
  final path=u.path.toLowerCase();
  if(path.endsWith('.pdf')||path.endsWith('.doc')||path.endsWith('.docx')||RegExp(r'(?:notification|advertisement|admit.card|answer.key|result|syllabus|redirect)').hasMatch(path)||u.queryParameters.keys.any((k)=>['url','redirect','redirect_url','next','target'].contains(k.toLowerCase())))return false;
  final specific=path.isNotEmpty&&path!='/'&& !RegExp(r'^/(?:home|index\.(?:html?|php)|careers?|recruitment|jobs?)/?$').hasMatch(path);
  final endpoint=RegExp(r'apply|application|registration|register|candidate|recruitment|recruit|online|login|job/').hasMatch('$path ${u.query.toLowerCase()}')||RegExp(r'^(?:apply|recruitment|registration|ibpsonline|rrbapply|candidate)\.').hasMatch(u.host);
  // A generic homepage is never a direct application unless it is a dedicated application portal.
  return (specific&&(explicit||endpoint))||(endpoint&&RegExp(r'^(?:apply|recruitment|registration|ibpsonline|rrbapply|candidate)\.').hasMatch(u.host));
}
class NoticeLinks {
  final List<String> applications,officialNotices;
  const NoticeLinks(this.applications,this.officialNotices);
}
NoticeLinks extractNoticeLinks(String raw,String sourceUrl,{required bool government,String employerDomain=''}){
  final root=noticeContent(raw);final base=Uri.tryParse(sourceUrl);
  if(base==null)return const NoticeLinks([],[]);
  final direct=<String>{},notices=<String>{};
  for(final anchor in root.querySelectorAll('a[href]')){
    final href=anchor.attributes['href']??'';if(href.trim().isEmpty)continue;
    Uri uri;try{uri=base.resolve(href);}catch(_){continue;}
    if(uri.scheme!='https'||uri.userInfo.isNotEmpty||!isOfficialHost(uri.host,government:government,employerDomain:employerDomain))continue;
    final label=tidy(anchor.text);
    Element? row=anchor.parent;
    while(row!=null&&row.localName!='tr'&&row!=root){row=row.parent;}
    final context=row?.localName=='tr'?(row!.children.map((cell)=>cell.text).join(' ')):((anchor.parent?.localName=='li'||anchor.parent?.localName=='p')?anchor.parent!.text:label);
    final combined='$label $context';
    final apply=RegExp(r'\b(?:apply(?: online| now| here)?|online application|application (?:form|link|portal)|registration(?: link)?|submit application)\b',caseSensitive:false).hasMatch(combined);
    if(apply&&isDirectApplication(uri.toString(),government:government,employerDomain:employerDomain,explicit:true)){direct.add(uri.toString());continue;}
    if(RegExp(r'\b(?:official (?:notice|notification|website|advertisement)|detailed notification|download notification|recruitment notice)\b',caseSensitive:false).hasMatch(combined))notices.add(uri.toString());
  }
  return NoticeLinks(direct.take(12).toList(),notices.take(12).toList());
}
