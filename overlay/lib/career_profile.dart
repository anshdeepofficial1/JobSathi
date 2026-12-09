/// Resume import is local and evidence-based. The review screen remains the authority.
/// Retains multiline sections and all links without inventing contact or demographic data.
Map<String,String> extractResume(String input, {Iterable<String> embeddedLinks = const []}) {
  final text=input.replaceAll('\r','').replaceAll('\u00a0',' ').replaceAll('\u200b','').replaceAll('\f','\n');
  final lines=<String>[];
  var bulletPending=false;
  for(final raw in text.split('\n')){
    final line=raw.trim();
    if(line.isEmpty)continue;
    if(RegExp(r'^[•●▪◦·◆■★*]$').hasMatch(line)){bulletPending=true;continue;}
    lines.add(bulletPending?'• $line':line);bulletPending=false;
  }
  final out=<String,String>{};
  final headings=<String,String>{
    'Qualification':r'education(?:al qualifications?)?|academic(?: background| qualifications?| history)?|qualifications?|educational background',
    'Experience':r'(?:work|professional|relevant|employment|industry|career|creative|freelance|technical|design) experience|experience|work history|employment history|internships?|professional experience & internships',
    'Skills':r'(?:(?:technical|professional|core|soft|key|computer|relevant|hard) )?skills(?: & (?:tools|technologies))?|technologies|tech stack|technical proficiencies|(?:key |core |professional )?competencies|technical expertise',
    'Projects':r'(?:(?:personal|academic|professional|selected|featured|key|major|relevant|side|development) )?projects(?: & portfolio)?|portfolio projects|portfolio|project experience|(?:selected |featured |relevant )?(?:creative work|work samples|design work)',
    '_certInterests':r'(?:relevant )?certifications? (?:&|and) interests',
    'Certifications':r'(?:relevant )?certificates?|certifications?(?: & training)?|courses|training(?: & certifications?)?|licenses & certifications',
    'Languages':r'languages(?: known| spoken)?|language proficiency',
    'Achievements':r'achievements(?: & awards)?|honou?rs(?: & awards)?|awards(?: & achievements)?|accomplishments|recognitions?',
    'Summary':r'(?:professional |career |personal )?summary|(?:career |professional )?objective|profile|about me|professional profile',
    'Professional links':r'(?:professional |social )?links|online profiles|contact links|websites',
    '_contact':r'contact(?: information| details)?|personal (?:details|information)',
    'Interests':r'interests(?: & hobbies)?|hobbies(?: & interests)?',
    '_other':r'references|declaration|additional information|extracurricular activities|volunteering|publications',
  };
  String normalize(String line)=>line.replaceAll(RegExp(r'^[\s•●▪◦·◆■★*]+'),'').replaceAll(RegExp(r'\s+'),' ').trim();
  String? heading(String line){
    final l=normalize(line).replaceAll(RegExp(r'[:–—-]\s*$'),'').trim();
    for(final e in headings.entries){if(RegExp('^(?:${e.value})\$',caseSensitive:false).hasMatch(l))return e.key;}
    return null;
  }
  void append(String k,String value){
    if(k.startsWith('_')||value.trim().isEmpty)return;
    final v=value.trim();final old=out[k];
    if(old==null){out[k]=v;}else{out[k]='$old\n$v';}
  }
  void read(String key,RegExp pattern){final m=pattern.firstMatch(text);if(m!=null){final v=m.group(1)?.trim()??'';if(v.isNotEmpty)out[key]=v;}}
  read('Email',RegExp(r'([A-Z0-9._%+\-]+@[A-Z0-9.\-]+\.[A-Z]{2,})',caseSensitive:false));
  final phones=RegExp(r'(?:^|[^\d])((?:\+91[ .-]?|\(\+91\)[ .-]?)?[6-9]\d{4}[ .-]?\d{5})(?!\d)',multiLine:true);
  for(final m in phones.allMatches(text)){final candidate=m.group(1)!;if(candidate.replaceAll(RegExp(r'\D'),'').length>=10){out['Phone']=candidate;break;}}
  read('Full name',RegExp(r'^\s*(?:full name|name)\s*[:–—-]\s*([^\n]+)',caseSensitive:false,multiLine:true));
  if(!out.containsKey('Full name')){
    for(final line in lines.take(6)){
      if(heading(line)!=null)continue;
      // A name should be a short independent heading, never an arbitrary job title or sentence.
      final candidate=line.split(RegExp(r'[|•]')).first.trim();
      if(RegExp(r"^[A-Za-z\u00c0-\u024f\u0900-\u097f\u0a00-\u0a7f][A-Za-z\u00c0-\u024f\u0900-\u097f\u0a00-\u0a7f .’'\-]{2,65}$",unicode:true).hasMatch(candidate)&&candidate.split(RegExp(r'\s+')).length>=2&&candidate.split(RegExp(r'\s+')).length<=5&&
          !RegExp(r'\b(?:resume|curriculum|vitae|profile|developer|engineer|student|summary|contact|designer|manager|analyst|specialist|professional|intern|graduate|university|college|portfolio|technology|science)\b',caseSensitive:false).hasMatch(candidate)){
        out['Full name']=candidate;break;
      }
    }
  }
  read('Date of birth',RegExp(r'(?:date of birth|DOB)\s*[:–—-]\s*(\d{1,2}[/.-]\d{1,2}[/.-]\d{4}|\d{4}-\d{2}-\d{2})',caseSensitive:false));
  read('Category',RegExp(r'^\s*(?:reservation category|category)\s*[:–—-]\s*(General|SC|ST|OBC(?:-NCL)?|EWS|UR)\b',caseSensitive:false,multiLine:true));
  read('State',RegExp(r'^\s*(?:state|state of residence)\s*[:–—-]\s*([^\n|]+)',caseSensitive:false,multiLine:true));
  read('District',RegExp(r'^\s*(?:district|city|location)\s*[:–—-]\s*([^\n|]+)',caseSensitive:false,multiLine:true));
  read('Address',RegExp(r'^\s*address\s*[:–—-]\s*([^\n]+)',caseSensitive:false,multiLine:true));
  read('Nationality',RegExp(r'^\s*nationality\s*[:–—-]\s*([^\n]+)',caseSensitive:false,multiLine:true));
  final header=lines.takeWhile((l)=>heading(l)==null).take(12).toList();
  final headerText=header.join('\n');
  if(out.containsKey('Full name')){
    final nameIndex=header.indexWhere((l)=>l==out['Full name']);
    if(nameIndex>=0&&nameIndex+1<header.length){
      final next=header[nameIndex+1];
      if(next.length<=100&&!RegExp(r'[@|0-9]|https?://').hasMatch(next)&&
          RegExp(r'\b(?:developer|editor|designer|engineer|analyst|student|manager|specialist|consultant|architect|writer|teacher|professional|scientist|intern|graduate)\b',caseSensitive:false).hasMatch(next)){
        out['Professional title']=next;
      }
    }
  }
  // Header address format City, State (postal code), without a Location: label.
  final location=RegExp(r'\b([A-Za-z][A-Za-z .-]{1,45}),[ \t]*([A-Za-z][A-Za-z .-]{1,35})[ \t]*\([ \t]*(\d{6})[ \t]*\)').firstMatch(headerText);
  if(location!=null){
    out.putIfAbsent('District',()=>location.group(1)!.trim());
    out.putIfAbsent('State',()=>location.group(2)!.trim());
    out.putIfAbsent('Address',()=>location.group(0)!.trim());
  }
  final links=<String>{};
  for(final raw in embeddedLinks){
    final uri=Uri.tryParse(raw.trim());
    if(uri!=null&&['http','https'].contains(uri.scheme.toLowerCase())&&uri.host.isNotEmpty)links.add(uri.toString());
  }
  final linkPattern=RegExp(r'(?:(?:https?://|www\.)[^\s<>|,;]+|(?:linkedin\.com/in/|github\.com/|gitlab\.com/|[a-z0-9-]+\.(?:vercel\.app|netlify\.app|github\.io))[^\s<>|,;]*)',caseSensitive:false);
  for(final m in linkPattern.allMatches(text)){final v=m.group(0)!.replaceAll(RegExp(r'[.,;:)\]]+$'),'');links.add(v.startsWith('http')?v:'https://$v');}
  String? current;
  for(final line in lines){
    final l=normalize(line);
    if(l.isEmpty)continue;
    final exact=heading(l);
    if(exact!=null){current=exact;continue;}
    bool matched=false;
    for(final e in headings.entries){
      final m=RegExp('^(?:${e.value})\\s*[:–—]\\s*(.+)\$',caseSensitive:false).firstMatch(l);
      if(m!=null){final same=current==e.key;current=e.key;append(e.key,same?line:m.group(1)!);matched=true;break;}
    }
    if(matched)continue;
    if(RegExp(r'^(?:email|phone|mobile|contact|address|location|date of birth|dob|nationality|category|state|district|name)\s*[:–—-]',caseSensitive:false).hasMatch(l))continue;
    if(out['Full name']==l||l==out['Email']||l==out['Phone'])continue;
    if(current=='_certInterests'){
      // Combined sections retain every entry. Dated or credential-labelled entries are certifications;
      // undated ambiguous entries are left for the user to review as interests.
      final dated=RegExp(r'\b(?:19|20)\d{2}\b|\b(?:certified|certificate|certification|credential|course)\b',caseSensitive:false).hasMatch(line);
      append(dated?'Certifications':'Interests',line);
    }else if(current!=null){append(current,line);}
  }
  if(links.isNotEmpty){out['Professional links']=links.join('\n');}
  final education=out['Qualification']??'';
  if(education.isNotEmpty){
    // Capture explicit institution and dates only within education (not experience/projects).
    final university=education.split('\n').firstWhere((l)=>RegExp(r'\b(?:university|college|institute|school|polytechnic)\b',caseSensitive:false).hasMatch(l),orElse:()=> '');
    if(university.isNotEmpty){
      out['University / School']=university.split(RegExp(r'\s*[|]\s*|\s+(?:19|20)\d{2}\b|\s+CGPA\s*:',caseSensitive:false)).first.trim();
    }
    final year=RegExp(r'(?:graduation|expected(?: graduation)?|passing|completed|class of)\s*[:–-]?\s*(20\d{2})',caseSensitive:false).firstMatch(education);
    if(year!=null)out['Graduation year']=year.group(1)!;
    else {
      // Prefer the year attached to the first higher-education institution; never
      // take a secondary-school completion year as the university graduation date.
      final institutionYear=RegExp(r'\b(20\d{2})\b').allMatches(university).lastOrNull;
      if(institutionYear!=null)out['Graduation year']=institutionYear.group(1)!;
      final range=RegExp(r'\b20\d{2}\s*(?:-|–|—|to)\s*(20\d{2})\b').firstMatch(education);
      if(range!=null&&!out.containsKey('Graduation year'))out['Graduation year']=range.group(1)!;
    }
  }
  return out;
}
/// Split imported projects on real list markers (not Role/Achievement sub-lines).
/// Keeps the full source description and associates detached year columns with their entry.
List<Map<String,String>> resumeProjectEntries(String source) {
  final entries=<Map<String,String>>[];
  final bullet=RegExp(r'^[•●▪◦·◆■★*]\s*');
  final lines=source.split('\n').map((l)=>l.trim()).where((l)=>l.isNotEmpty).toList();
  if(!lines.any((l)=>bullet.hasMatch(l)))return [];
  Map<String,String>? item;
  for(final raw in lines){
    final newItem=bullet.hasMatch(raw);
    final line=raw.replaceFirst(bullet,'').trim();
    if(line.isEmpty)continue;
    if(newItem){
      final date=RegExp(r'\s+(20\d{2})$').firstMatch(line);
      final content=date==null?line:line.substring(0,date.start).trim();
      final colon=content.indexOf(':');
      final title=colon>0?content.substring(0,colon).trim():content;
      item={'title':title,'description':colon>0?content.substring(colon+1).trim():'','date':date?.group(1)??''};
      entries.add(item);
    }else if(item!=null){
      if(RegExp(r'^20\d{2}$').hasMatch(line)&&item['date']!.isEmpty){item['date']=line;continue;}
      item['description']=[item['description']!,line].where((s)=>s.isNotEmpty).join('\n');
    }
  }
  return entries;
}
List<String> terms(String value)=>value.toLowerCase().split(RegExp(r'[,;\n]+')).map((s)=>s.trim()).where((s)=>s.isNotEmpty).toList();
bool hasTerm(String text,String term)=>RegExp(r'(^|[^a-z0-9])'+RegExp.escape(term.toLowerCase())+r'([^a-z0-9]|$)').hasMatch(text.toLowerCase());
const roleKeywords=<String,List<String>>{
 'Office / IT':['computer','software','developer','engineer','data','analyst','assistant','clerk','office','technology','it support','programmer','admin','web','cyber','network'],
 'Railways':['railway','rrb','rrc'], 'Banking':['bank','ibps','sbi','finance','accountant','accounting','financial'],
 'Defence':['army','navy','police','defence','air force','armed'], 'Teaching':['teacher','faculty','professor','lecturer','teaching'],
 'Healthcare':['health','medical','nurse','doctor','pharmacist','hospital'], 'Engineering':['engineer','engineering','technical','technician'],
 'Sales / Marketing':['sales','marketing','business development','customer success'], 'Other jobs':[],
};
bool matchesPreferences(Map<String,dynamic> p,{required String sector,required String title,required String category,required String location,required String salary,required String employment,required String workplace,String summary='',String ageRequirement='',String experienceRequirement=''}) {
  final sectorChoice=(p['Career sector']??'Both').toString();
  if(sectorChoice!='Both'&&sectorChoice!=sector)return false;
  final roles=terms((p['Preferred roles']??'').toString());
  final hay='$title $category'.toLowerCase();
  if(roles.isNotEmpty&&!roles.contains('any')&&!roles.any((r)=>hasTerm(hay,r)||(roleKeywords.entries.where((e)=>e.key.toLowerCase()==r).expand((e)=>e.value).any((k)=>hasTerm(hay,k)))))return false;
  final target=(p['Preferred locations']??'').toString();
  if(target.isNotEmpty&&target!='Anywhere in India'&&location.isNotEmpty&&!terms(target).any((v)=>hasTerm(location,v))&&!hasTerm(location,'remote')&&!hasTerm(location,'india'))return false;
  final style=(p['Workplace']??'Any').toString();
  if(style!='Any'&&workplace.isNotEmpty&&!workplace.toLowerCase().contains(style.toLowerCase().replaceAll('-',''))&&!workplace.toLowerCase().contains(style.toLowerCase()))return false;
  final kind=(p['Employment type']??'Any').toString();
  if(kind!='Any'&&employment.isNotEmpty&&!employment.toLowerCase().replaceAll(RegExp(r'[^a-z]'),'').contains(kind.toLowerCase().replaceAll(RegExp(r'[^a-z]'),'')))return false;
  final dob=DateTime.tryParse((p['Date of birth']??'').toString());
  final ageRange=RegExp(r'\b(\d{2})\s*(?:-|–|to)\s*(\d{2})\s*(?:years?|yrs?)',caseSensitive:false).firstMatch(ageRequirement);
  if(dob!=null&&ageRange!=null&&['','General','Prefer not to say'].contains((p['Category']??'').toString())){
    final now=DateTime.now();var age=now.year-dob.year;if(now.month<dob.month||(now.month==dob.month&&now.day<dob.day))age--;
    final lower=int.parse(ageRange.group(1)!),upper=int.parse(ageRange.group(2)!);
    // Government age is often assessed on a different cutoff date, so do not exclude near a boundary.
    if(age<lower-1||age>upper+1)return false;
  }
  if(['Student','Fresher'].contains(p['Career stage'])){
    final required=RegExp(r'(?:minimum|at least)\s+(\d+)\s*(?:years?|yrs?)',caseSensitive:false).firstMatch(experienceRequirement);
    if(required!=null&&int.parse(required.group(1)!)>0)return false;
  }
  final min=double.tryParse((p['Minimum salary']??'').toString().replaceAll(',',''));
  if(min!=null&&min>0&&RegExp(r'per month|/month|monthly|per annum|per year|/year|annual',caseSensitive:false).hasMatch(salary)&&RegExp(r'₹|INR|Rs',caseSensitive:false).hasMatch(salary)){
    final amounts=RegExp(r'\d[\d,]*(?:\.\d+)?').allMatches(salary).map((m)=>double.tryParse(m.group(0)!.replaceAll(',',''))??0).toList();
    if(amounts.isNotEmpty&&!RegExp(r'lakh|lac|crore|\bLPA\b|\d\s*[kK]\b',caseSensitive:false).hasMatch(salary)){
      final max=amounts.reduce((a,b)=>a>b?a:b);final monthly=RegExp(r'annum|year|annual',caseSensitive:false).hasMatch(salary)?max/12:max;
      if(monthly<min)return false;
    }
  }
  return true;
}
class ResumeAssessment {
  final int score;
  final Map<String,bool> checks;
  final List<String> matched,missing;
  ResumeAssessment(this.score,this.checks,this.matched,this.missing);
}
ResumeAssessment assessResume(Map<String,dynamic> p,String targetKeywords){
  bool present(String k)=>(p[k]??'').toString().trim().isNotEmpty;
  final checks={'Name':present('Full name'),'Contact email':RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch((p['Email']??'').toString()),'Phone':present('Phone'),'Education':present('Qualification'),'Skills':present('Skills'),'Experience or projects':present('Experience')||present('Projects'),'Professional summary':present('Summary'),'Achievements or certifications':present('Achievements')||present('Certifications')};
  final keywords=terms(targetKeywords).toSet().toList();
  final data=['Qualification','Skills','Experience','Projects','Summary','Certifications','Achievements'].map((k)=>p[k]??'').join(' ');
  final matched=keywords.where((k)=>hasTerm(data,k)).toList(),missing=keywords.where((k)=>!hasTerm(data,k)).toList();
  final base=checks.values.where((v)=>v).length/checks.length;
  final score=keywords.isEmpty?(base*100).round():(base*65+matched.length/keywords.length*35).round();
  return ResumeAssessment(score,checks,matched,missing);
}
