/// Local, deterministic profile extraction and matching. Missing data stays missing.
Map<String,String> extractResume(String input) {
  final text=input.replaceAll('\r','');
  final lines=text.split('\n').map((s)=>s.trim()).where((s)=>s.isNotEmpty).toList();
  final out=<String,String>{};
  void read(String key,RegExp pattern){final m=pattern.firstMatch(text);if(m!=null)out[key]=m.group(1)!.trim();}
  read('Email',RegExp(r'([\w.+-]+@[\w.-]+\.[A-Za-z]{2,})'));
  read('Phone',RegExp(r'(?:^|\s)((?:\+91[ -]?)?[6-9]\d{4}[ -]?\d{5})(?!\d)',multiLine:true));
  read('Full name',RegExp(r'^\s*(?:full name|name)\s*:\s*([^\n]+)',caseSensitive:false,multiLine:true));
  if(!out.containsKey('Full name')){
    for(final line in lines.take(4)){if(RegExp(r'^[A-Za-z][A-Za-z .’-]{2,65}$').hasMatch(line)&&line.split(RegExp(r'\s+')).length>=2&&!RegExp(r'resume|curriculum|profile|developer|engineer|student|summary|contact|designer|manager|analyst',caseSensitive:false).hasMatch(line)){out['Full name']=line;break;}}
  }
  final sections=<String,String>{
    'Qualification':r'education(?:al qualifications?)?|academic background|qualifications?',
    'Experience':r'(?:work |professional |employment )?experience|internships?',
    'Skills':r'(?:technical |professional |core )?skills|technologies|competencies',
    'Projects':r'(?:personal |academic |professional )?projects',
    'Certifications':r'certificates?|certifications?|courses',
    'Languages':r'languages',
    'Achievements':r'achievements|awards',
    'Summary':r'(?:professional |career )?summary|objective|profile',
  };
  String? current;
  for(final line in lines){
    bool matched=false;
    for(final e in sections.entries){
      final m=RegExp('^(?:${e.value})\\s*[:–-]?\\s*(.*)\$',caseSensitive:false).firstMatch(line);
      if(m!=null && (m.group(1)!.isEmpty||line.contains(':'))){current=e.key;final v=m.group(1)!.trim();if(v.isNotEmpty)out[current]=v;matched=true;break;}
    }
    if(!matched&&current!=null){if(!line.contains('@'))out[current]=[out[current]??'',line].where((s)=>s.isNotEmpty).join('\n');}
  }
  read('Professional links',RegExp(r'((?:https?://)?(?:www\.)?(?:linkedin\.com/in/|github\.com/)[^\s,;]+)',caseSensitive:false));
  read('Date of birth',RegExp(r'(?:date of birth|DOB)\s*[:–-]\s*(\d{1,2}[/.-]\d{1,2}[/.-]\d{4}|\d{4}-\d{2}-\d{2})',caseSensitive:false));
  return out;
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
