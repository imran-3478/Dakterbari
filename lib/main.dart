// Daktarbari - ডাক্তারবাড়ী  |  Phase 1 MVP
// Bengali UI, big buttons/text (elderly-friendly), local sample data.
// Backend: Supabase-ready service layer stub (see BackendService below).
import 'dart:convert';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

// ---------- Business info (exact, from client) ----------
const kAppName = 'Daktarbari - ডাক্তারবাড়ী';
const kSlogan = 'Always আপনার পাশে...';
const kMobile = '01721604349';
const kWhatsApp = '+8801721604349';
const kAddress = 'কুচলীপাড়া, বেড়বাড়ী, নলুয়া, সখিপুর, টাঙ্গাইল';

// ---------- Theme ----------
const kPrimary = Color(0xFF0B7A75); // teal-green
const kSecondary = Color(0xFF0E5FA8); // medical blue
const kBg = Colors.white;

void main() => runApp(const DaktarbariApp());

class DaktarbariApp extends StatelessWidget {
  const DaktarbariApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: kPrimary),
        scaffoldBackgroundColor: kBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: kPrimary,
          foregroundColor: Colors.white,
          centerTitle: true,
          titleTextStyle: TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(fontSize: 18),
          bodyMedium: TextStyle(fontSize: 16),
          titleLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          titleMedium: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          labelStyle: const TextStyle(fontSize: 17),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: kPrimary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(58),
            textStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

// ---------- Helpers ----------
Future<void> _launch(BuildContext context, Uri uri, String failMsg) async {
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(failMsg, style: const TextStyle(fontSize: 17))),
    );
  }
}

Future<void> callPhone(BuildContext context) =>
    _launch(context, Uri.parse('tel:$kMobile'), 'কল করা যায়নি। সরাসরি কল করুন: $kMobile');

Future<void> openWhatsApp(BuildContext context, [String? text]) {
  final msg = text == null ? '' : '?text=${Uri.encodeComponent(text)}';
  return _launch(context, Uri.parse('https://wa.me/8801721604349$msg'),
      'WhatsApp খোলা যায়নি। নম্বর: $kWhatsApp');
}

void showDone(BuildContext context, String msg) {
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      icon: const Icon(Icons.check_circle, color: kPrimary, size: 56),
      title: const Text('ধন্যবাদ!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      content: Text(msg, style: const TextStyle(fontSize: 17)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('ঠিক আছে', style: TextStyle(fontSize: 18))),
      ],
    ),
  );
}

// ---------- Local store (Phase 1; replaced by Supabase later) ----------
class LocalStore {
  static final List<Map<String, String>> requests = [];
  static void add(String type, String details) {
    requests.insert(0, {
      'type': type,
      'details': details,
      'time': DateTime.now().toString().substring(0, 16),
      'status': 'অপেক্ষমাণ',
    });
  }
}

// ---------- Shared cart ----------
class CartStore {
  static final Map<Medicine, int> items = {};
  static int get count => items.values.fold(0, (a, b) => a + b);
  static int get total => items.entries.fold(0, (a, e) => a + e.key.price * e.value);
}

// ---------- Backend: Supabase REST (live) ----------
const kSupabaseUrl = 'https://wixoyxfllhgbnlnghvwz.supabase.co';
const kSupabaseKey = 'sb_publishable_0ZpBuEe6CUKyjF5FAzY07A_4SKHepI8'; // publishable (public) key

class BackendService {
  static Map<String, String> get _headers => {
        'apikey': kSupabaseKey,
        'Authorization': 'Bearer $kSupabaseKey',
        'Content-Type': 'application/json',
      };

  /// POST a row; returns created row map when [returning], else true/false success.
  static Future<dynamic> _post(String table, Map<String, dynamic> body, {bool returning = false}) async {
    try {
      final res = await http
          .post(
            Uri.parse('$kSupabaseUrl/rest/v1/$table'),
            headers: {..._headers, if (returning) 'Prefer': 'return=representation'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        if (returning) {
          final decoded = jsonDecode(res.body);
          if (decoded is List && decoded.isNotEmpty) return decoded.first;
          return null;
        }
        return true;
      }
      return returning ? null : false;
    } catch (_) {
      return returning ? null : false;
    }
  }

  static Future<bool> submitOrder({
    required Map<Medicine, int> cart,
    required String name,
    required String phone,
    required String address,
    required int total,
  }) async {
    final itemsText = cart.entries.map((e) => '${e.key.name} ×${e.value}').join(', ');
    LocalStore.add('মেডিসিন অর্ডার', '$itemsText | মোট ৳$total | $name, $phone, $address');
    final order = await _post('orders', {
      'customer_name': name,
      'customer_phone': phone,
      'delivery_address': address,
      'total_bdt': total,
    }, returning: true);
    if (order == null) return false;
    final orderId = order['id'];
    var ok = true;
    for (final e in cart.entries) {
      final r = await _post('order_items', {
        'order_id': orderId,
        if (e.key.id != null) 'medicine_id': e.key.id,
        'medicine_name': e.key.name,
        'unit_price_bdt': e.key.price,
        'quantity': e.value,
      });
      if (r != true) ok = false;
    }
    return ok;
  }

  static Future<bool> submitAppointment({
    required String department,
    required String name,
    required String phone,
    required DateTime? date,
    required String time,
  }) async {
    final d = date == null ? 'তারিখ জানানো হয়নি' : '${date.day}/${date.month}/${date.year}';
    LocalStore.add('ডাক্তার অ্যাপয়েন্টমেন্ট', '$department বিভাগ | $d, $time | $name, $phone');
    final r = await _post('appointments', {
      'department': department,
      'patient_name': name,
      'patient_phone': phone,
      if (date != null)
        'preferred_date': '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
      'preferred_time': time,
    });
    return r == true;
  }

  static Future<bool> submitServiceRequest({
    required String serviceType, // dental|homeo|lab_test|home_service|ambulance|free_advice
    required String label,
    required String name,
    required String phone,
    required String details,
  }) async {
    LocalStore.add(label, '$details | $name, $phone');
    final r = await _post('service_requests', {
      'service_type': serviceType,
      'customer_name': name,
      'customer_phone': phone,
      'details': details,
    });
    return r == true;
  }

  /// Upload prescription photo to Supabase Storage bucket 'prescriptions'.
  /// Returns public URL on success, null on failure.
  static Future<String?> uploadPrescriptionImage(Uint8List bytes, String phone) async {
    final safePhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final filename = '${DateTime.now().millisecondsSinceEpoch}_$safePhone.jpg';
    try {
      final res = await http
          .post(
            Uri.parse('$kSupabaseUrl/storage/v1/object/prescriptions/$filename'),
            headers: {
              'apikey': kSupabaseKey,
              'Authorization': 'Bearer $kSupabaseKey',
              'Content-Type': 'image/jpeg',
              'x-upsert': 'true',
            },
            body: bytes,
          )
          .timeout(const Duration(seconds: 60));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return '$kSupabaseUrl/storage/v1/object/public/prescriptions/$filename';
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> submitPrescription({
    required String name,
    required String phone,
    required String address,
    String? imagePath,
  }) async {
    LocalStore.add('প্রেসক্রিপশন', '$name, $phone, $address');
    final r = await _post('prescriptions', {
      'customer_name': name,
      'customer_phone': phone,
      'address': address,
      if (imagePath != null) 'image_path': imagePath,
    });
    return r == true;
  }

  /// Live medicine list; null/empty => caller falls back to sample data.
  static Future<List<Medicine>?> fetchMedicines() async {
    try {
      final res = await http
          .get(Uri.parse('$kSupabaseUrl/rest/v1/medicines?select=*&is_active=eq.true&order=name'), headers: _headers)
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final rows = jsonDecode(res.body) as List;
      if (rows.isEmpty) return null;
      return rows.map((r) => Medicine(
            r['name'] ?? '',
            r['generic'] ?? '',
            r['company'] ?? '',
            r['pack_size'] ?? '',
            (r['price_bdt'] as num?)?.round() ?? 0,
            id: r['id'] as String?,
          )).toList();
    } catch (_) {
      return null;
    }
  }
}

const kOfflineNote = '\n(ইন্টারনেটে পাঠানো যায়নি — অনুরোধটি ফোনে সেভ আছে। জরুরি হলে কল করুন: 01721604349)';

// ---------- Splash ----------
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainShell()));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: kPrimary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            LogoMark(size: 120, light: true),
            SizedBox(height: 20),
            Text('ডাক্তারবাড়ী', style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Colors.white)),
            SizedBox(height: 8),
            Text(kSlogan, style: TextStyle(fontSize: 20, color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

class LogoMark extends StatelessWidget {
  final double size;
  final bool light;
  const LogoMark({super.key, this.size = 64, this.light = false});
  @override
  Widget build(BuildContext context) {
    // Real client logo (circular crop of assets/logo.jpg).
    return ClipOval(
      child: Image.asset('assets/logo_circle.png', width: size, height: size, fit: BoxFit.cover),
    );
  }
}

// ---------- Home ----------
class ServiceItem {
  final String title, subtitle;
  final IconData icon;
  final Color color;
  final Widget Function() page;
  const ServiceItem(this.title, this.subtitle, this.icon, this.color, this.page);
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onGoMedicines: () => setState(() => tab = 1)),
      const MedicineScreen(),
      const CartScreen(),
      const MyRequestsScreen(),
      const ContactScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        backgroundColor: Colors.white,
        indicatorColor: kPrimary.withOpacity(0.15),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: kPrimary), label: 'হোম'),
          const NavigationDestination(icon: Icon(Icons.medication_outlined), selectedIcon: Icon(Icons.medication, color: kPrimary), label: 'ওষুধ'),
          NavigationDestination(
            icon: Badge(isLabelVisible: CartStore.count > 0, label: Text('${CartStore.count}'), child: const Icon(Icons.shopping_cart_outlined)),
            selectedIcon: Badge(isLabelVisible: CartStore.count > 0, label: Text('${CartStore.count}'), child: const Icon(Icons.shopping_cart, color: kPrimary)),
            label: 'কার্ট',
          ),
          const NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long, color: kPrimary), label: 'আমার অর্ডার'),
          const NavigationDestination(icon: Icon(Icons.support_agent_outlined), selectedIcon: Icon(Icons.support_agent, color: kPrimary), label: 'যোগাযোগ'),
        ],
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  final VoidCallback? onGoMedicines;
  const HomeScreen({super.key, this.onGoMedicines});

  @override
  Widget build(BuildContext context) {
    final services = <ServiceItem>[
      ServiceItem('মেডিসিন সাপ্লাই', 'E-Pharmacy', Icons.medication, kPrimary, () => const MedicineScreen()),
      ServiceItem('দাঁতের ডাক্তার', 'সিরিয়াল বুকিং', Icons.medical_services, kSecondary, () => const RequestFormScreen(type: 'দাঁতের ডাক্তার', serviceType: 'dental', hint: 'দাঁতের সমস্যা লিখুন (যেমন: দাঁত ব্যথা)')),
      ServiceItem('ডাক্তার অ্যাপয়েন্টমেন্ট', 'সিরিয়াল নিন', Icons.calendar_month, const Color(0xFF2E7D32), () => const AppointmentScreen()),
      ServiceItem('হোমিও ডাক্তার', 'পরামর্শ ও সিরিয়াল', Icons.spa, const Color(0xFF6A8E3F), () => const RequestFormScreen(type: 'হোমিও ডাক্তার', serviceType: 'homeo', hint: 'আপনার সমস্যা লিখুন')),
      ServiceItem('পরীক্ষা-নিরীক্ষা', 'ল্যাব টেস্ট বুকিং', Icons.biotech, const Color(0xFF7B4FA6), () => const RequestFormScreen(type: 'পরীক্ষা-নিরীক্ষা', serviceType: 'lab_test', hint: 'কোন পরীক্ষা করাতে চান লিখুন (যেমন: রক্ত পরীক্ষা)')),
      ServiceItem('হোম সার্ভিস', 'বাসায় নার্সিং', Icons.home, const Color(0xFFC26A1B), () => const RequestFormScreen(type: 'হোম সার্ভিস', serviceType: 'home_service', hint: 'কী সেবা লাগবে লিখুন (যেমন: ইনজেকশন, ড্রেসিং)')),
      ServiceItem('এম্বুলেন্স', 'জরুরি সেবা', Icons.emergency, const Color(0xFFC62828), () => const AmbulanceScreen()),
      ServiceItem('ফ্রী পরামর্শ', 'স্বাস্থ্য পরামর্শ', Icons.support_agent, const Color(0xFF00838F), () => const RequestFormScreen(type: 'ফ্রী পরামর্শ', serviceType: 'free_advice', hint: 'আপনার প্রশ্ন / সমস্যা লিখুন')),
    ];
    const categories = ['সব ওষুধ', 'জ্বর-ব্যথা', 'গ্যাস্ট্রিক', 'অ্যালার্জি', 'অ্যান্টিবায়োটিক', 'ভিটামিন', 'সিরাপ'];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        titleSpacing: 16,
        title: const Row(children: [
          LogoMark(size: 42),
          SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ডাক্তারবাড়ী', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: kPrimary)),
            Row(children: [
              Icon(Icons.location_on, size: 14, color: Colors.grey),
              Text(' সখিপুর, টাঙ্গাইল', style: TextStyle(fontSize: 13, color: Colors.grey)),
            ]),
          ]),
        ]),
        actions: [
          IconButton(onPressed: () => callPhone(context), icon: const Icon(Icons.call, color: kPrimary, size: 28)),
          IconButton(onPressed: () => openWhatsApp(context, 'আসসালামু আলাইকুম, ডাক্তারবাড়ী থেকে সেবা নিতে চাই।'), icon: const Icon(Icons.chat, color: Color(0xFF25D366), size: 28)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        children: [
          // Prominent rounded search (Arogga/MedEasy style)
          InkWell(
            onTap: onGoMedicines,
            borderRadius: BorderRadius.circular(30),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F5),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: const Color(0xFFD9E6E6)),
              ),
              child: const Row(children: [
                Icon(Icons.search, color: kPrimary, size: 28),
                SizedBox(width: 10),
                Text('ওষুধ খুঁজুন...', style: TextStyle(fontSize: 18, color: Colors.grey)),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          // Offer banner
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [kPrimary, kSecondary]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(children: [
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ঘরে বসে ওষুধ অর্ডার করুন', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
                  SizedBox(height: 6),
                  Text('প্রেসক্রিপশন পাঠান, আমরা পৌঁছে দেব\nAlways আপনার পাশে...', style: TextStyle(fontSize: 15, color: Colors.white70)),
                ]),
              ),
              const LogoMark(size: 76),
            ]),
          ),
          const SizedBox(height: 18),
          // Category chips
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) => ActionChip(
                label: Text(categories[i], style: TextStyle(fontSize: 16, color: i == 0 ? Colors.white : kPrimary, fontWeight: FontWeight.bold)),
                backgroundColor: i == 0 ? kPrimary : const Color(0xFFE6F4F3),
                side: BorderSide.none,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                onPressed: onGoMedicines,
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('আমাদের সেবাসমূহ', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: services.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 14,
              crossAxisSpacing: 10,
              childAspectRatio: 0.72,
            ),
            itemBuilder: (context, i) {
              final s = services[i];
              return InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => s.page())),
                child: Column(children: [
                  Container(
                    width: 64, height: 64,
                    decoration: BoxDecoration(color: s.color.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
                    child: Icon(s.icon, size: 34, color: s.color),
                  ),
                  const SizedBox(height: 8),
                  Text(s.title, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, height: 1.15)),
                ]),
              );
            },
          ),
          const SizedBox(height: 8),
          // Prescription banner card
          InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrescriptionScreen())),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: const Color(0xFFE6F4F3), borderRadius: BorderRadius.circular(20), border: Border.all(color: kPrimary.withOpacity(0.35))),
              child: const Row(children: [
                Icon(Icons.upload_file, color: kPrimary, size: 46),
                SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('প্রেসক্রিপশন আপলোড করুন', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: kPrimary)),
                    Text('ছবি পাঠান, ফার্মাসিস্ট যাচাই করে দাম জানিয়ে দেবেন', style: TextStyle(fontSize: 15)),
                  ]),
                ),
                Icon(Icons.arrow_forward_ios, color: kPrimary),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: ElevatedButton.icon(onPressed: () => callPhone(context), icon: const Icon(Icons.call, size: 26), label: const Text('কল করুন'))),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton.icon(
              onPressed: () => openWhatsApp(context, 'আসসালামু আলাইকুম, ডাক্তারবাড়ী থেকে সেবা নিতে চাই।'),
              icon: const Icon(Icons.chat, size: 26),
              label: const FittedBox(fit: BoxFit.scaleDown, child: Text('WhatsApp', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 17))),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF25D366)),
            )),
          ]),
          const SizedBox(height: 16),
          const Center(child: Text('$kAddress\n$kMobile', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 14))),
        ],
      ),
    );
  }
}

// ---------- Cart tab ----------
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  @override
  Widget build(BuildContext context) {
    final entries = CartStore.items.entries.toList();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('আমার কার্ট')),
      body: entries.isEmpty
          ? const Center(child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.shopping_cart_outlined, size: 90, color: Colors.grey),
                SizedBox(height: 16),
                Text('কার্ট খালি আছে', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                SizedBox(height: 8),
                Text('ওষুধ ট্যাব থেকে ওষুধ যোগ করুন', style: TextStyle(fontSize: 17, color: Colors.grey)),
              ]),
            ))
          : Column(children: [
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: entries.length,
                  itemBuilder: (context, i) {
                    final e = entries[i];
                    return Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFE3ECEC))),
                      child: ListTile(
                        leading: const CircleAvatar(radius: 26, backgroundColor: Color(0xFFE6F4F3), child: Icon(Icons.medication, color: kPrimary)),
                        title: Text(e.key.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                        subtitle: Text('৳${e.key.price} × ${e.value} = ৳${e.key.price * e.value}', style: const TextStyle(fontSize: 15)),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(icon: const Icon(Icons.remove_circle, color: kPrimary, size: 30),
                              onPressed: () => setState(() => e.value == 1 ? CartStore.items.remove(e.key) : CartStore.items[e.key] = e.value - 1)),
                          Text('${e.value}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          IconButton(icon: const Icon(Icons.add_circle, color: kPrimary, size: 30),
                              onPressed: () => setState(() => CartStore.items[e.key] = e.value + 1)),
                        ]),
                      ),
                    );
                  },
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: ElevatedButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckoutScreen(cart: Map.of(CartStore.items)))),
                    child: Text('অর্ডার করুন (${CartStore.count}টি) • মোট ৳${CartStore.total}'),
                  ),
                ),
              ),
            ]),
    );
  }
}

// ---------- Medicine (E-Pharmacy, sample data) ----------
class Medicine {
  final String name, generic, company, pack;
  final int price;
  final String? id; // Supabase row id when fetched live
  const Medicine(this.name, this.generic, this.company, this.pack, this.price, {this.id});
}

// SAMPLE data only — client must provide real list + prices (Phase 2: Supabase `medicines` table).
const kMedicines = <Medicine>[
  Medicine('Napa 500mg', 'Paracetamol', 'Beximco', '10টি ট্যাবলেট', 15),
  Medicine('Napa Extra', 'Paracetamol + Caffeine', 'Beximco', '10টি ট্যাবলেট', 30),
  Medicine('Ace 500mg', 'Paracetamol', 'Square', '10টি ট্যাবলেট', 15),
  Medicine('Seclo 20mg', 'Omeprazole', 'Square', '10টি ক্যাপসুল', 60),
  Medicine('Losectil 20mg', 'Omeprazole', 'Eskayef', '10টি ক্যাপসুল', 55),
  Medicine('Maxpro 20mg', 'Esomeprazole', 'Renata', '10টি ট্যাবলেট', 90),
  Medicine('Histacin 4mg', 'Chlorpheniramine', 'Square', '10টি ট্যাবলেট', 10),
  Medicine('Alatrol 10mg', 'Cetirizine', 'Square', '10টি ট্যাবলেট', 25),
  Medicine('Fexo 120mg', 'Fexofenadine', 'Square', '10টি ট্যাবলেট', 80),
  Medicine('Monas 10mg', 'Montelukast', 'Acme', '10টি ট্যাবলেট', 150),
  Medicine('Azithrocin 500mg', 'Azithromycin', 'Beximco', '3টি ট্যাবলেট', 105),
  Medicine('Ciprocin 500mg', 'Ciprofloxacin', 'Square', '10টি ট্যাবলেট', 120),
  Medicine('Flamex 500mg', 'Flucloxacillin', 'Square', '10টি ক্যাপসুল', 110),
  Medicine('Orsaline-N', 'ORS', 'SMC', '1 প্যাকেট', 8),
  Medicine('Antacid Plus', 'Aluminium + Magnesium', 'Square', '10টি ট্যাবলেট', 20),
  Medicine('Sergel 20mg', 'Esomeprazole', 'Healthcare', '10টি ক্যাপসুল', 85),
  Medicine('Econorm', 'Saccharomyces', 'Renata', '6টি ক্যাপসুল', 180),
  Medicine('Calbo-D', 'Calcium + Vitamin D', 'Square', '10টি ট্যাবলেট', 70),
  Medicine('Neuro-B', 'Vitamin B1+B6+B12', 'Square', '10টি ট্যাবলেট', 60),
  Medicine('Adovas Syrup', 'Herbal Cough Syrup', 'Square', '100ml বোতল', 90),
];

class MedicineScreen extends StatefulWidget {
  const MedicineScreen({super.key});
  @override
  State<MedicineScreen> createState() => _MedicineScreenState();
}

class _MedicineScreenState extends State<MedicineScreen> {
  String query = '';
  Map<Medicine, int> get cart => CartStore.items;
  List<Medicine> medicines = kMedicines;

  @override
  void initState() {
    super.initState();
    BackendService.fetchMedicines().then((live) {
      if (live != null && mounted) setState(() => medicines = live);
    });
  }

  int get cartCount => CartStore.count;
  int get cartTotal => CartStore.total;

  @override
  Widget build(BuildContext context) {
    final list = medicines.where((m) =>
        m.name.toLowerCase().contains(query.toLowerCase()) ||
        m.generic.toLowerCase().contains(query.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('মেডিসিন সাপ্লাই')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: TextField(
              onChanged: (v) => setState(() => query = v),
              style: const TextStyle(fontSize: 18),
              decoration: const InputDecoration(
                hintText: 'ওষুধ খুঁজুন...',
                prefixIcon: Icon(Icons.search, size: 28),
              ),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              itemCount: list.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.68,
              ),
              itemBuilder: (context, i) {
                final m = list[i];
                final qty = cart[m] ?? 0;
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE3ECEC)),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 3))],
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 84,
                        width: double.infinity,
                        decoration: BoxDecoration(color: const Color(0xFFE6F4F3), borderRadius: BorderRadius.circular(14)),
                        child: const Icon(Icons.medication, size: 52, color: kPrimary),
                      ),
                      const SizedBox(height: 10),
                      Text(m.name, maxLines: 2, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold, height: 1.15)),
                      const SizedBox(height: 3),
                      Text('${m.generic} • ${m.company}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                      Text(m.pack, style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('৳${m.price}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: kPrimary)),
                          qty == 0
                              ? ElevatedButton(
                                  onPressed: () => setState(() => cart[m] = 1),
                                  style: ElevatedButton.styleFrom(minimumSize: const Size(76, 42), padding: const EdgeInsets.symmetric(horizontal: 10)),
                                  child: const Text('যোগ করুন', style: TextStyle(fontSize: 14.5)),
                                )
                              : Row(mainAxisSize: MainAxisSize.min, children: [
                                  IconButton(iconSize: 30, padding: EdgeInsets.zero, constraints: const BoxConstraints(),
                                      onPressed: () => setState(() => qty == 1 ? cart.remove(m) : cart[m] = qty - 1),
                                      icon: const Icon(Icons.remove_circle, color: kPrimary)),
                                  Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('$qty', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                                  IconButton(iconSize: 30, padding: EdgeInsets.zero, constraints: const BoxConstraints(),
                                      onPressed: () => setState(() => cart[m] = qty + 1),
                                      icon: const Icon(Icons.add_circle, color: kPrimary)),
                                ]),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (cartCount > 0)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: ElevatedButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckoutScreen(cart: Map.of(cart)))),
                  child: Text('অর্ডার করুন ($cartCountটি) • মোট ৳$cartTotal'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class CheckoutScreen extends StatefulWidget {
  final Map<Medicine, int> cart;
  const CheckoutScreen({super.key, required this.cart});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();

  int get total => widget.cart.entries.fold(0, (a, e) => a + e.key.price * e.value);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('অর্ডার নিশ্চিত করুন')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ...widget.cart.entries.map((e) => Card(
                  child: ListTile(
                    title: Text('${e.key.name} × ${e.value}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    trailing: Text('৳${e.key.price * e.value}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                )),
            const SizedBox(height: 8),
            Text('সর্বমোট: ৳$total (ডেলিভারি চার্জ পরে জানানো হবে)', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: kPrimary)),
            const SizedBox(height: 20),
            BigField(controller: name, label: 'আপনার নাম *', icon: Icons.person),
            const SizedBox(height: 14),
            BigField(controller: phone, label: 'মোবাইল নম্বর *', icon: Icons.phone, keyboard: TextInputType.phone),
            const SizedBox(height: 14),
            BigField(controller: address, label: 'ডেলিভারির ঠিকানা *', icon: Icons.home, lines: 2),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final ok = await BackendService.submitOrder(cart: widget.cart, name: name.text.trim(), phone: phone.text.trim(), address: address.text.trim(), total: total);
                if (mounted) {
                  showDone(context, 'আপনার অর্ডার পৌঁছেছে। আমরা কল করে নিশ্চিত করব।\nজরুরি হলে কল করুন: $kMobile${ok ? '' : kOfflineNote}');
                }
              },
              child: const Text('অর্ডার পাঠান'),
            ),
          ],
        ),
      ),
    );
  }
}

class BigField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType keyboard;
  final int lines;
  const BigField({super.key, required this.controller, required this.label, required this.icon, this.keyboard = TextInputType.text, this.lines = 1});
  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboard,
      maxLines: lines,
      style: const TextStyle(fontSize: 18),
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 28)),
      validator: (v) => (v == null || v.trim().isEmpty) ? 'এই ঘরটি পূরণ করুন' : null,
    );
  }
}

// ---------- Prescription upload (real: camera/gallery + Supabase Storage) ----------
class PrescriptionScreen extends StatefulWidget {
  const PrescriptionScreen({super.key});
  @override
  State<PrescriptionScreen> createState() => _PrescriptionScreenState();
}

class _PrescriptionScreenState extends State<PrescriptionScreen> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  Uint8List? photoBytes;
  bool sending = false;

  Future<void> pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source, imageQuality: 80, maxWidth: 1600);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (mounted) setState(() => photoBytes = bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ছবি নেওয়া যায়নি। আবার চেষ্টা করুন।', style: TextStyle(fontSize: 17))),
        );
      }
    }
  }

  void showPickSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.camera_alt, size: 32, color: kPrimary),
            title: const Text('ক্যামেরা দিয়ে ছবি তুলুন', style: TextStyle(fontSize: 19)),
            onTap: () { Navigator.pop(ctx); pickPhoto(ImageSource.camera); },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library, size: 32, color: kPrimary),
            title: const Text('গ্যালারি থেকে ছবি বেছে নিন', style: TextStyle(fontSize: 19)),
            onTap: () { Navigator.pop(ctx); pickPhoto(ImageSource.gallery); },
          ),
        ]),
      ),
    );
  }

  Future<void> submit() async {
    if (!formKey.currentState!.validate()) return;
    if (photoBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('প্রথমে প্রেসক্রিপশনের ছবি বেছে নিন।', style: TextStyle(fontSize: 17))),
      );
      return;
    }
    setState(() => sending = true);
    final imageUrl = await BackendService.uploadPrescriptionImage(photoBytes!, phone.text.trim());
    final ok = await BackendService.submitPrescription(
      name: name.text.trim(),
      phone: phone.text.trim(),
      address: address.text.trim(),
      imagePath: imageUrl,
    );
    if (!mounted) return;
    setState(() => sending = false);
    if (imageUrl != null && ok) {
      showDone(context, 'প্রেসক্রিপশন পৌঁছেছে। যাচাই করে দাম জানিয়ে কল করব।');
    } else {
      showDone(context, 'ছবি আপলোড করা যায়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন, অথবা WhatsApp-এ ছবি পাঠান / কল করুন: 01721604349');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('প্রেসক্রিপশন পাঠান')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('প্রেসক্রিপশনের ছবি পাঠান। আমাদের ফার্মাসিস্ট যাচাই করে ওষুধের দাম জানিয়ে দেবেন। আপনার সম্মতি ছাড়া অর্ডার হবে না।',
                style: TextStyle(fontSize: 17)),
            const SizedBox(height: 18),
            InkWell(
              onTap: sending ? null : showPickSheet,
              child: Container(
                height: 220,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: kPrimary, width: 2),
                  borderRadius: BorderRadius.circular(18),
                ),
                clipBehavior: Clip.antiAlias,
                child: photoBytes == null
                    ? const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.camera_alt, size: 64, color: kPrimary),
                          SizedBox(height: 10),
                          Text('এখানে চাপ দিয়ে ছবি তুলুন / বেছে নিন',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('ক্যামেরা অথবা গ্যালারি', style: TextStyle(fontSize: 14, color: Colors.grey)),
                        ],
                      )
                    : Stack(fit: StackFit.expand, children: [
                        Image.memory(photoBytes!, fit: BoxFit.cover),
                        Positioned(
                          right: 8, top: 8,
                          child: Row(children: [
                            FloatingActionButton.small(
                              heroTag: 'changePhoto',
                              backgroundColor: kPrimary,
                              onPressed: sending ? null : showPickSheet,
                              child: const Icon(Icons.edit, color: Colors.white),
                            ),
                            const SizedBox(width: 8),
                            FloatingActionButton.small(
                              heroTag: 'removePhoto',
                              backgroundColor: Colors.red,
                              onPressed: sending ? null : () => setState(() => photoBytes = null),
                              child: const Icon(Icons.delete, color: Colors.white),
                            ),
                          ]),
                        ),
                      ]),
              ),
            ),
            const SizedBox(height: 18),
            BigField(controller: name, label: 'রোগীর নাম *', icon: Icons.person),
            const SizedBox(height: 14),
            BigField(controller: phone, label: 'মোবাইল নম্বর *', icon: Icons.phone, keyboard: TextInputType.phone),
            const SizedBox(height: 14),
            BigField(controller: address, label: 'ঠিকানা *', icon: Icons.home, lines: 2),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: sending ? null : submit,
              child: sending
                  ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)),
                      SizedBox(width: 12),
                      Text('পাঠানো হচ্ছে...'),
                    ])
                  : const Text('পাঠান'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => openWhatsApp(context, 'আসসালামু আলাইকুম, প্রেসক্রিপশনের ছবি পাঠাতে চাই।'),
              icon: const Icon(Icons.chat),
              label: const Text('WhatsApp-এ ছবি পাঠান', style: TextStyle(fontSize: 18)),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Doctor appointment ----------
class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({super.key});
  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AppointmentScreenState extends State<AppointmentScreen> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  String department = 'মেডিসিন';
  DateTime? date;
  String time = 'সকাল';

  static const departments = ['মেডিসিন', 'শিশু', 'গাইনি', 'হৃদরোগ', 'চর্মরোগ', 'অর্থোপেডিক', 'চোখ', 'কান-নাক-গলা'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ডাক্তার অ্যাপয়েন্টমেন্ট')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('বিভাগ বেছে নিন', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: departments.map((d) => ChoiceChip(
                    label: Text(d, style: const TextStyle(fontSize: 17)),
                    selected: department == d,
                    selectedColor: kPrimary.withOpacity(0.2),
                    onSelected: (_) => setState(() => department = d),
                  )).toList(),
            ),
            const SizedBox(height: 20),
            BigField(controller: name, label: 'রোগীর নাম *', icon: Icons.person),
            const SizedBox(height: 14),
            BigField(controller: phone, label: 'মোবাইল নম্বর *', icon: Icons.phone, keyboard: TextInputType.phone),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_month, size: 28),
              label: Text(date == null ? 'তারিখ বেছে নিন' : 'তারিখ: ${date!.day}/${date!.month}/${date!.year}', style: const TextStyle(fontSize: 18)),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(58), backgroundColor: Colors.white),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 60)),
                );
                if (picked != null) setState(() => date = picked);
              },
            ),
            const SizedBox(height: 16),
            const Text('কোন সময়ে আসতে চান?', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Row(
              children: ['সকাল', 'দুপুর', 'বিকাল', 'সন্ধ্যা'].map((t) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(t, style: const TextStyle(fontSize: 16)),
                        selected: time == t,
                        selectedColor: kPrimary.withOpacity(0.2),
                        onSelected: (_) => setState(() => time = t),
                      ),
                    ),
                  )).toList(),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final ok = await BackendService.submitAppointment(department: department, name: name.text.trim(), phone: phone.text.trim(), date: date, time: time);
                if (mounted) showDone(context, 'সিরিয়ালের অনুরোধ পৌঁছেছে। কল করে সময় নিশ্চিত করব।${ok ? '' : kOfflineNote}');
              },
              child: const Text('সিরিয়ালের অনুরোধ পাঠান'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Generic request form (Dental / Homeo / Test / Home / Free advice) ----------
class RequestFormScreen extends StatefulWidget {
  final String type;
  final String serviceType;
  final String hint;
  const RequestFormScreen({super.key, required this.type, required this.serviceType, required this.hint});
  @override
  State<RequestFormScreen> createState() => _RequestFormScreenState();
}

class _RequestFormScreenState extends State<RequestFormScreen> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  final details = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.type)),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BigField(controller: name, label: 'আপনার নাম *', icon: Icons.person),
            const SizedBox(height: 14),
            BigField(controller: phone, label: 'মোবাইল নম্বর *', icon: Icons.phone, keyboard: TextInputType.phone),
            const SizedBox(height: 14),
            TextFormField(
              controller: details,
              maxLines: 4,
              style: const TextStyle(fontSize: 18),
              decoration: InputDecoration(labelText: widget.hint, alignLabelWithHint: true),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final ok = await BackendService.submitServiceRequest(serviceType: widget.serviceType, label: widget.type, name: name.text.trim(), phone: phone.text.trim(), details: details.text.trim());
                if (mounted) showDone(context, 'আপনার অনুরোধ পৌঁছেছে। শীঘ্রই কল করব।${ok ? '' : kOfflineNote}');
              },
              child: const Text('অনুরোধ পাঠান'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => callPhone(context),
              icon: const Icon(Icons.call),
              label: const Text('সরাসরি কল করুন: $kMobile', style: TextStyle(fontSize: 18)),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Ambulance ----------
class AmbulanceScreen extends StatelessWidget {
  const AmbulanceScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('এম্বুলেন্স'), backgroundColor: const Color(0xFFC62828)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.emergency, size: 110, color: Color(0xFFC62828)),
            const SizedBox(height: 20),
            const Text('জরুরি এম্বুলেন্স দরকার?', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            const Text('এখনই কল করুন — আমরা দ্রুত পৌঁছানোর চেষ্টা করব।', textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              onPressed: () => callPhone(context),
              icon: const Icon(Icons.call, size: 30),
              label: const Text('কল করুন: $kMobile'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC62828), minimumSize: const Size.fromHeight(70)),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => openWhatsApp(context, 'জরুরি এম্বুলেন্স দরকার।'),
              icon: const Icon(Icons.chat, size: 28),
              label: const FittedBox(fit: BoxFit.scaleDown, child: Text('WhatsApp করুন', maxLines: 1, softWrap: false)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF25D366)),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- My requests ----------
class MyRequestsScreen extends StatelessWidget {
  const MyRequestsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('আমার অর্ডার / অনুরোধ')),
      body: LocalStore.requests.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('এখনো কোনো অর্ডার বা অনুরোধ পাঠাননি।\nহোম স্ক্রিন থেকে সেবা বেছে নিন।',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: LocalStore.requests.length,
              itemBuilder: (context, i) {
                final r = LocalStore.requests[i];
                return Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ListTile(
                    leading: const Icon(Icons.receipt_long, color: kPrimary, size: 34),
                    title: Text(r['type']!, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    subtitle: Text('${r['details']}\n${r['time']}', style: const TextStyle(fontSize: 15)),
                    trailing: Chip(label: Text(r['status']!, style: const TextStyle(fontSize: 14))),
                  ),
                );
              },
            ),
    );
  }
}

// ---------- Contact / About ----------
class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('যোগাযোগ ও ঠিকানা')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Center(child: LogoMark(size: 100)),
          const SizedBox(height: 16),
          const Center(child: Text('ডাক্তারবাড়ী', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold))),
          const Center(child: Text(kSlogan, style: TextStyle(fontSize: 18, color: Colors.grey))),
          const SizedBox(height: 26),
          const Card(child: ListTile(leading: Icon(Icons.location_on, color: kPrimary, size: 32), title: Text('ঠিকানা', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), subtitle: Text(kAddress, style: TextStyle(fontSize: 17)))),
          const Card(child: ListTile(leading: Icon(Icons.phone, color: kPrimary, size: 32), title: Text('মোবাইল', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), subtitle: Text(kMobile, style: TextStyle(fontSize: 17)))),
          const Card(child: ListTile(leading: Icon(Icons.chat, color: Color(0xFF25D366), size: 32), title: Text('WhatsApp', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), subtitle: Text(kWhatsApp, style: TextStyle(fontSize: 17)))),
          const SizedBox(height: 22),
          ElevatedButton.icon(onPressed: () => callPhone(context), icon: const Icon(Icons.call, size: 28), label: const Text('কল করুন')),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => openWhatsApp(context, 'আসসালামু আলাইকুম, ডাক্তারবাড়ী থেকে সেবা নিতে চাই।'),
            icon: const Icon(Icons.chat, size: 28),
            label: const FittedBox(fit: BoxFit.scaleDown, child: Text('WhatsApp করুন', maxLines: 1, softWrap: false)),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF25D366)),
          ),
        ],
      ),
    );
  }
}
