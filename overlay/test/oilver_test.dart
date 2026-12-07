import 'package:flutter_test/flutter_test.dart';
import 'package:job_finder_app/sathi.dart';
void main() {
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
}
