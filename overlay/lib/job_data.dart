import 'dart:convert';
import 'package:flutter/material.dart';
import 'notice_parser.dart';

const privateBoards = <String,List<String>>{
  'CRED':['cred','cred.club'],
  '100ms':['100ms','100ms.live'],
  'JumpCloud':['jumpcloud','jumpcloud.com'],
  'Drivetrain':['drivetrain','drivetrain.ai'],
  'Acceldata':['acceldata','acceldata.io'],
  'Entrata':['entrata','entrata.com'],
  'Saviynt':['saviynt','saviynt.com'],
};
const employerDomains = <String,String>{
  'SSC':'ssc.gov.in','UPSC':'upsc.gov.in','IBPS':'ibps.in','SBI':'sbi.co.in',
  'Indian Railways':'indianrailways.gov.in','Indian Army':'joinindianarmy.nic.in',
  'Indian Navy':'joinindiannavy.gov.in','Indian Air Force':'indianairforce.nic.in',
  'Punjab PSSSB':'sssb.punjab.gov.in','ISRO':'isro.gov.in','DRDO':'drdo.gov.in',
  'AIIMS':'aiims.edu','India Post':'indiapost.gov.in','RBI':'rbi.org.in',
  'CRED':'cred.club','100ms':'100ms.live','JumpCloud':'jumpcloud.com','Drivetrain':'drivetrain.ai','Acceldata':'acceldata.io','Entrata':'entrata.com','Saviynt':'saviynt.com',
};
String employerFor(String title) {
  final rules=<String,String>{
    r'\bSSC\b|Staff Selection Commission':'SSC',r'\bUPSC\b|Union Public Service Commission':'UPSC',
    r'\bIBPS\b':'IBPS',r'\bSBI\b|State Bank of India':'SBI',r'\bRRB\b|\bRRC\b|Railways?':'Indian Railways',
    r'Indian Army':'Indian Army',r'Indian Navy':'Indian Navy',r'Indian Air Force':'Indian Air Force',
    r'\bPSSSB\b':'Punjab PSSSB',r'\bISRO\b':'ISRO',r'\bDRDO\b':'DRDO',r'\bAIIMS\b':'AIIMS',r'India Post':'India Post',r'\bRBI\b|Reserve Bank of India':'RBI',
  };
  for(final e in rules.entries){if(RegExp(e.key,caseSensitive:false).hasMatch(title))return e.value;}
  final prefix=title.split(RegExp(r'\s+(?:Recruitment|Vacanc(?:y|ies)|Jobs?|Hiring|Apply)\b|\s+[–—-]\s+',caseSensitive:false)).first.trim();
  return prefix.isNotEmpty&&prefix.length<=50&&prefix!=title?prefix:'Recruiting department';
}
String decodedText(String raw) => raw.replaceAll(RegExp(r'<(?:br\s*/?|/p|/div|/li|/h[1-6]|/tr)>',caseSensitive:false), '\n').replaceAll(RegExp(r'<[^>]+>'), ' ').replaceAll('&nbsp;', ' ').replaceAll('&amp;', '&').replaceAll('&quot;', '"').replaceAll('&#39;', "'").replaceAll('&#8211;', '–').replaceAll('&#8377;', '₹').replaceAll('&ndash;', '–').replaceAll(RegExp(r'[ \t\r]+'),' ').replaceAll(RegExp(r'\n\s*\n'),'\n').trim();
Map<String,String> extractRequirements(String raw) {
  final text=decodedText(raw);
  final result=<String,String>{};
  final patterns=<String,String>{
    'Age requirement':r'(?:age limit|age requirement|age criteria|minimum age|maximum age)(?:\s*\([^\n)]*\))?\s*[:–-]?\s*([^\n]{2,160})',
    'Experience':r'(?:experience(?: required)?|work experience)\s*[:–-]\s*([^\n]{2,140})|((?:at least\s+|minimum\s+)?\d{1,2}(?:\s*[-–]\s*\d{1,2}|\+)?\s*(?:years?|yrs?)\s+(?:of\s+)?(?:relevant\s+|professional\s+|work\s+)?experience)',
    'Salary':r'(?:salary|pay scale|pay level|remuneration|stipend|compensation)\s*[:–-]?\s*((?:₹|Rs\.?|INR|USD|\$|£|€|Pay Level|Level|\d)[^\n]{0,120})',
    'Qualification':r'(?:educational qualification|qualification(?:s)?|eligibility criteria|education)\s*[:–-]\s*([^\n]{2,160})',
    'Deadline':r'(?:last date(?: to apply)?|application deadline|closing date)\s*[:–-]?\s*([^\n]{2,100})',
    'Exam date':r'(?:exam(?:ination)? date|date of (?:the )?exam(?:ination)?|written test date)\s*[:–-]\s*([^\n]{2,100})',
    'Application fee':r'(?:application fee|exam(?:ination)? fee)\s*[:–-]\s*([^\n]{2,160})',
    'Selection process':r'(?:selection process|selection procedure|recruitment process)\s*[:–-]\s*([^\n]{2,180})',
    'Service bond':r'(?:service bond|employment bond|bond period|bond requirement|bond)\s*[:–-]\s*([^\n]{2,160})',
    'Benefits':r'(?:benefits|perks)\s*[:–-]\s*([^\n]{2,160})',
    'Vacancies':r'(?:total vacancies|total posts|number of vacancies)\s*[:–-]?\s*(\d[\d,]*)',
  };
  for(final e in patterns.entries){
    final match=RegExp(e.value,caseSensitive:false).firstMatch(text);
    if(match!=null){final value=(match.group(1)??(match.groupCount>1?match.group(2):null)??'').trim();if(value.isNotEmpty)result[e.key]=value;}
  }
  result.addAll(structuredRequirements(raw));
  return result;
}
bool indiaLocation(String value) => RegExp(r'\b(india|bengaluru|bangalore|mumbai|delhi|gurugram|gurgaon|noida|hyderabad|pune|chennai|kolkata|ahmedabad|chandigarh|mohali|kochi|jaipur|indore|worldwide|anywhere)\b',caseSensitive:false).hasMatch(value);
List<Map<String,String>> parseLever(String employer,String raw) {
  final response=jsonDecode(raw);
  if(response is! List) throw const FormatException('Invalid company board');
  final jobs=<Map<String,String>>[];
  for(final item in response){
    if(item is! Map)continue;
    final categories=item['categories'] is Map?item['categories'] as Map:{};
    final location=(categories['location']??'').toString();
    final allLocations=categories['allLocations'];
    if(!indiaLocation('$location ${allLocations??""}'))continue;
    final title=(item['text']??'').toString(),url=(item['hostedUrl']??'').toString(),apply=(item['applyUrl']??'').toString();
    if(title.isEmpty||Uri.tryParse(url)?.scheme!='https'||!isDirectApplication(apply,government:false,employerDomain:privateBoards[employer]?[1]??'',explicit:true))continue;
    final summary=<String>[(item['descriptionPlain']??item['description']??'').toString(),for(final list in (item['lists'] is List?item['lists'] as List:[]))if(list is Map)'${list['text']??""}\n${decodedText((list['content']??"").toString())}',(item['additionalPlain']??'').toString()].where((s)=>s.isNotEmpty).join('\n\n');
    final salary=(item['salaryDescriptionPlain']??'').toString();
    final range=item['salaryRange'];
    final salaryRange=range is Map&&range['min']!=null&&range['max']!=null?'${range['currency']??""} ${range['min']} – ${range['max']} ${range['interval']??""}'.trim():'';
    final date=item['createdAt'];
    jobs.add({'title':title,'url':url,'source':'$employer careers','summary':summary,'date':date is int?DateTime.fromMillisecondsSinceEpoch(date,isUtc:true).toIso8601String():'','sector':'Private','employer':employer,'domain':privateBoards[employer]?[1]??'','location':location,'employment':(categories['commitment']??'').toString(),'workplace':(item['workplaceType']??'').toString(),'applyUrl':apply,'salary':salaryRange.isNotEmpty?salaryRange:salary});
  }
  return jobs;
}

class EmployerLogo extends StatelessWidget {
  final String employer,domain; final double size; final bool government;
  const EmployerLogo({Key? key,required this.employer,this.domain='',this.size=52,this.government=false}):super(key:key);
  @override Widget build(BuildContext context){
    const local={'Google':'GoogleLogo.png','Microsoft':'MicrosoftLogo.png','Apple':'AppleLogo.png','Spotify':'SpotifyLogo.png','PhonePe':'PhonePeLogo.png'};
    final fallback=government?Icon(Icons.account_balance_rounded,size:size*.55,color:const Color(0xFF344900)):Center(child:Text(employer.trim().isEmpty?'?':employer.trim().split(RegExp(r'\s+')).take(2).map((w)=>w[0].toUpperCase()).join(),style:TextStyle(fontSize:size*.28,fontWeight:FontWeight.w800,color:const Color(0xFF253600))));
    return Container(width:size,height:size,padding:EdgeInsets.all(size*.13),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(size*.27),border:Border.all(color:const Color(0xFFE5E8DE))),child:government?fallback:local.containsKey(employer)?Image.asset('lib/homeScreen/assets/images/${local[employer]}',fit:BoxFit.contain,errorBuilder:(_,__,___)=>fallback):domain.isNotEmpty?Image.network('https://www.google.com/s2/favicons?domain=${Uri.encodeComponent(domain)}&sz=128',fit:BoxFit.contain,errorBuilder:(_,__,___)=>fallback):fallback);
  }
}
