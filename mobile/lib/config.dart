// Adresse de l'API PHP. À ADAPTER selon votre situation :
//
//  - Téléphone en USB + « adb reverse tcp:8080 tcp:80 » (cas du guide) : 127.0.0.1:8080
//  - Émulateur Android  : http://10.0.2.2/diag-sol/api
//  - Téléphone en Wi-Fi : l'adresse IP du PC (ex. http://192.168.1.20/diag-sol/api)
//  - Simulateur iOS     : http://localhost/diag-sol/api
const String apiBase = 'http://127.0.0.1:8080/diag-sol/api';
