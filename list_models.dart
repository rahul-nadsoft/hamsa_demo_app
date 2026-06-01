import 'dart:convert';
import 'dart:io';

void main() async {
  final apiKey = '5b42680e-46f2-4366-b2e1-49aac52d9681';
  final url = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models?key=\$apiKey');
  
  final request = await HttpClient().getUrl(url);
  final response = await request.close();
  final responseBody = await response.transform(utf8.decoder).join();
  
  print(responseBody);
}
