package com.jobsathi.app

import android.content.Context
import org.jsoup.Jsoup
import org.json.JSONArray
import org.json.JSONObject

data class Job(val title:String,val url:String,val source:String)
val sources = linkedMapOf("FreeJobAlert" to "https://www.freejobalert.com/", "SSC" to "https://ssc.gov.in/", "UPSC" to "https://upsc.gov.in/", "IBPS" to "https://www.ibps.in/", "Railway RRB" to "https://www.rrbcdg.gov.in/", "Punjab PSSSB" to "https://sssb.punjab.gov.in/")
fun fetchJobs(): List<Job> {
 val result=mutableListOf<Job>()
 for ((name,url) in sources) {
  try {
   val doc=Jsoup.connect(url).timeout(12000).userAgent("JobSathi/1.0 recruitment link reader").get()
   for(a in doc.select("a[href]")) {
    val title=a.text().trim(); val link=a.absUrl("href")
    if(title.length in 18..220 && link.startsWith("https://") && Regex("(?i)recruitment|vacanc|apply online|notification|advertisement|exam notice").containsMatchIn(title)) result.add(Job(title,link,name))
   }
  } catch(_:Exception){}
 }
 return result.distinctBy { it.url.substringBefore('#') }.take(200)
}
class Store(ctx:Context) {
 private val p=ctx.getSharedPreferences("career",Context.MODE_PRIVATE)
 fun get(k:String,d:String="")=p.getString(k,d)?:d
 fun set(k:String,v:String){p.edit().putString(k,v).apply()}
 fun jobs():List<Job> = runCatching { val a=JSONArray(get("jobs","[]")); (0 until a.length()).map{ val o=a.getJSONObject(it); Job(o.getString("title"),o.getString("url"),o.getString("source")) } }.getOrDefault(emptyList())
 fun cache(j:List<Job>){set("jobs",JSONArray(j.map { JSONObject().put("title",it.title).put("url",it.url).put("source",it.source) }).toString())}
}
