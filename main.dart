import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

// Copie l’adresse affichée dans Firebase, Realtime Database.
const databaseUrl = 'https://reparetoi-50576-default-rtdb.firebaseio.com';

bool firebaseOk = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyDBvOIl6iKlwwSz3bHej1-3K4vKfIOE1Lw',
        authDomain: 'reparetoi-50576.firebaseapp.com',
        projectId: 'reparetoi-50576',
        storageBucket: 'reparetoi-50576.firebasestorage.app',
        messagingSenderId: '534612532913',
        appId: '1:534612532913:web:3db0115d6ec8cbf20d4c90',
        databaseURL: databaseUrl,
      ),
    );
    final hote = Uri.tryParse(databaseUrl.trim())?.host ?? '';
    firebaseOk = hote.endsWith('.firebaseio.com') ||
        hote.endsWith('.firebasedatabase.app');
    if (firebaseOk) base('techs');
    if (firebaseOk) compter();
  } catch (e) {
    firebaseOk = false;
    debugPrint('Firebase : $e');
  }
  pageDemandee = Uri.base.fragment;
  await lireStyle();
  runApp(const App());
}

const services = {
  'Internet / Wi-Fi': Icons.wifi,
  'Imprimante': Icons.print,
  'Ordinateur lent': Icons.speed,
  'Virus / piratage': Icons.bug_report,
  'Installation': Icons.settings_input_component,
  'Formation': Icons.school,
};

// ---------- Une adresse par page, pour pouvoir la partager ----------
// Exemple : https://reparetoi.netlify.app/#/imprimante
final adresses = <String, Widget Function()>{
  '/probleme': () => const Groupe('J’ai un problème'),
  '/outils': () => const Groupe('Outils'),
  '/apprendre': () => const Groupe('Apprendre'),
  '/internet': () => const Solutions('Internet / Wi-Fi'),
  '/imprimante': () => const Solutions('Imprimante'),
  '/ordinateur-lent': () => const Solutions('Ordinateur lent'),
  '/virus': () => const Solutions('Virus / piratage'),
  '/installation': () => const Solutions('Installation'),
  '/top-windows': () => const TopWindows(),
  '/mes-demandes': () => const MesDemandes(),
  '/test-vitesse': () => const TestVitesse(),
  '/mon-ordi': () => const MonOrdi(),
  '/cartouche': () => const Cartouche(),
  '/logiciels': () => const Logiciels(),
  '/logiciel': () => const LogicielRepareToi(),
  '/trucs-astuces': () => const Astuces(),
  '/routeur': () => const Routeur(),
  '/formation': () => const Formation(),
  '/conseils': () => const Conseils(),
  '/proteger': () => const Donnees(),
  '/demander-solution': () => const DemanderSolution(),
  '/qui-sommes-nous': () => const QuiSommesNous(),
  '/nous-joindre': () => const Joindre(),
  '/confidentialite': () => const Confidentialite(),
  '/avis': () => const DonnerAvis(),
  '/proposer-contenu': () => const ProposerContenu(),
  '/commandite': () => const ProposerCommandite(),
  '/connexion': () => const Compte(),
  '/techniciens': () => const NosTechniciens(),
  '/comment-ca-marche': () => const CommentCaMarche(),
  '/bloquer-pubs': () => const BloquerPubs(),
};

// Retrouve la page d’une adresse, y compris la fiche d’un technicien.
Widget? pagePour(String? nom) {
  final page = adresses[nom];
  if (page != null) return page();
  final m = RegExp(r'^/technicien/([A-Za-z0-9]{10,128})$').firstMatch(nom ?? '');
  return m == null ? null : FicheTechnicien(m.group(1)!);
}

// Adresse d’une page, ou null si elle n’est pas partageable.
String? adresseDe(Widget page) {
  if (page is FicheTechnicien) return '/technicien/${page.uid}';
  for (final a in adresses.entries) {
    final autre = a.value();
    if (autre.runtimeType != page.runtimeType) continue;
    if (page is Groupe && page.nom != (autre as Groupe).nom) continue;
    if (page is Solutions && page.service != (autre as Solutions).service) {
      continue;
    }
    return a.key;
  }
  return null;
}

// Page demandée dans le lien au moment d’ouvrir le site.
String? pageDemandee;

Route<dynamic> routePour(String? nom, Widget page) => MaterialPageRoute(
    settings: RouteSettings(name: nom), builder: (_) => page);

void aller(BuildContext context, Widget page) =>
    Navigator.push(context, routePour(adresseDe(page), page));

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
      valueListenable: styleChoisi,
      builder: (context, _, __) => MaterialApp(
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: ValueListenableBuilder<bool>(
            valueListenable: bloque,
            builder: (context, b, _) => b ? const EcranBloque() : child!,
          ),
        ),
        title: 'RépareToi',
        debugShowCheckedModeBanner: false,
        theme: theme(styleActuel()),
        home: const Porte(),
        // On passe toujours par l’accueil (et la page de bienvenue) d’abord.
        onGenerateInitialRoutes: (_) => [routePour('/', const Porte())],
        onGenerateRoute: (r) {
          final page = pagePour(r.name);
          return page == null
              ? routePour('/', const Porte())
              : routePour(r.name, page);
        },
      ));
}

const version = '1.0-Beta';

// ---------- Les 3 styles au choix ----------
class Style {
  final String nom;
  final Brightness clarte;
  final Color fond, carte, texte, accent, surAccent;
  final List<(Color, Color)> tuiles; // (fond, icône et texte)
  const Style(this.nom, this.clarte, this.fond, this.carte, this.texte,
      this.accent, this.surAccent, this.tuiles);
}

const styles = <String, Style>{
  'chaleureux': Style(
      'Chaleureux',
      Brightness.light,
      Color(0xFFFFF7ED),
      Color(0xFFFFFFFF),
      Color(0xFF3B2A20),
      Color(0xFFC2410C),
      Color(0xFFFFFFFF), [
    (Color(0xFFFFEDD5), Color(0xFF9A3412)),
    (Color(0xFFCCFBF1), Color(0xFF115E59)),
    (Color(0xFFFEF3C7), Color(0xFF92400E)),
    (Color(0xFFFCE7F3), Color(0xFF9D174D)),
    (Color(0xFFDCFCE7), Color(0xFF166534)),
    (Color(0xFFEDE9FE), Color(0xFF5B21B6)),
  ]),
  'doux': Style(
      'Bleu doux',
      Brightness.light,
      Color(0xFFF1F6FF),
      Color(0xFFFFFFFF),
      Color(0xFF14233F),
      Color(0xFF2563EB),
      Color(0xFFFFFFFF), [
    (Color(0xFFDBEAFE), Color(0xFF1D4ED8)),
    (Color(0xFFE0E7FF), Color(0xFF4338CA)),
    (Color(0xFFCFFAFE), Color(0xFF155E75)),
    (Color(0xFFDCFCE7), Color(0xFF166534)),
    (Color(0xFFF3E8FF), Color(0xFF7E22CE)),
    (Color(0xFFE2E8F0), Color(0xFF334155)),
  ]),
  'sombre': Style(
      'Sombre',
      Brightness.dark,
      Color(0xFF1E1B2E),
      Color(0xFF2B2740),
      Color(0xFFFFF4E6),
      Color(0xFFF59E0B),
      Color(0xFF241A05), [
    (Color(0xFF4A3420), Color(0xFFFCD34D)),
    (Color(0xFF1F4744), Color(0xFF5EEAD4)),
    (Color(0xFF3B2F63), Color(0xFFC4B5FD)),
    (Color(0xFF55293F), Color(0xFFF9A8D4)),
    (Color(0xFF24452F), Color(0xFF86EFAC)),
    (Color(0xFF243B5E), Color(0xFF93C5FD)),
  ]),
};

final styleChoisi = ValueNotifier<String>('chaleureux');

Style styleActuel() => styles[styleChoisi.value] ?? styles['chaleureux']!;

Future<void> lireStyle() async {
  try {
    final v = (await SharedPreferences.getInstance()).getString('style');
    if (v != null && styles.containsKey(v)) styleChoisi.value = v;
  } catch (_) {}
}

Future<void> choisirStyle(String cle) async {
  styleChoisi.value = cle;
  try {
    await (await SharedPreferences.getInstance()).setString('style', cle);
  } catch (_) {}
}

ThemeData theme(Style s) {
  final couleurs =
      ColorScheme.fromSeed(seedColor: s.accent, brightness: s.clarte).copyWith(
          primary: s.accent,
          onPrimary: s.surAccent,
          surface: s.fond,
          onSurface: s.texte);
  final forme = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
  return ThemeData(
    colorScheme: couleurs,
    scaffoldBackgroundColor: s.fond,
    appBarTheme: AppBarTheme(
        backgroundColor: s.fond, foregroundColor: s.texte, centerTitle: true),
    cardTheme: CardThemeData(color: s.carte, shape: forme),
  );
}

class BoutonStyle extends StatelessWidget {
  final bool compact;
  const BoutonStyle({this.compact = false, super.key});

  void choisir(BuildContext context) => showModalBottomSheet<void>(
          context: context,
          builder: (c) => SafeArea(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final e in styles.entries)
                  ListTile(
                    leading: CircleAvatar(
                        backgroundColor: e.value.fond,
                        child: Icon(Icons.circle, color: e.value.accent)),
                    title: Text(e.value.nom),
                    trailing: styleChoisi.value == e.key
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () {
                      Navigator.pop(c);
                      choisirStyle(e.key);
                    },
                  ),
              ]),
            ),
          ),
        );

  @override
  Widget build(BuildContext context) => compact
      ? IconButton(
          tooltip: 'Changer le style',
          icon: const Icon(Icons.palette),
          onPressed: () => choisir(context))
      : TextButton.icon(
          icon: const Icon(Icons.palette),
          label: const Text('Changer le style'),
          onPressed: () => choisir(context));
}

class Page extends StatelessWidget {
  final String titre;
  final List<Widget> enfants;
  const Page(this.titre, this.enfants, {super.key});

  // Ordinateur : présentation d’un site web.
  Widget grandEcran(BuildContext context) {
    final accueil = titre == 'RépareToi';
    return Scaffold(
      appBar: const EnTeteWeb(),
      floatingActionButton:
          titre == 'Messagerie' ? null : const BoutonChat(),
      body: ListView(children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: accueil ? 1140 : 900),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!accueil) ...[
                      Text(titre,
                          style: const TextStyle(
                              fontSize: 30, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 16),
                    ],
                    ...enTuiles(enfants),
                    if (accueil ||
                        pagePour(ModalRoute.of(context)?.settings.name) !=
                            null) ...[
                      const SizedBox(height: 16),
                      const BoutonPartager(),
                    ],
                    if (Navigator.canPop(context)) ...[
                      const SizedBox(height: 24),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Retour'),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ],
                  ]),
            ),
          ),
        ),
        const PiedWeb(),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => ordinateur(context)
      ? grandEcran(context)
      : Scaffold(
        appBar: AppBar(
            title: titre == 'RépareToi'
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Image.memory(base64Decode(logoPng),
                        width: 40, height: 40,
                        filterQuality: FilterQuality.medium),
                    const SizedBox(width: 10),
                    Text.rich(TextSpan(
                        style: TextStyle(fontWeight: FontWeight.w800),
                        children: [
                          TextSpan(text: 'Répare'),
                          TextSpan(
                              text: 'Toi',
                              style: TextStyle(
                                  color: styleActuel().accent)),
                        ])),
                    const SizedBox(width: 8),
                    const Text('Version $version',
                        style: TextStyle(fontSize: 11)),
                    const AccesEquipe(),
                    const PastilleCredits(),
                  ]))
                : Text(titre),
            actions: [
              if (titre != 'RépareToi') const BoutonAccueil(),
            ]),
        floatingActionButton:
            titre == 'Messagerie' ? null : const BoutonChat(),
        bottomNavigationBar: const SafeArea(
          child: Padding(
            padding: EdgeInsets.all(8),
            child: Text('RépareToi · Une production RSL Informatique\n© 2026 Tous droits réservés · Version $version',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 11)),
          ),
        ),
        body: SafeArea(
            child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width >= 1200 ? 1100 : 800),
            child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                children: [
                  ...enTuiles(enfants),
                  if (pagePour(ModalRoute.of(context)?.settings.name) != null ||
                      titre == 'RépareToi') ...[
                    const SizedBox(height: 16),
                    const BoutonPartager(),
                  ],
                  if (Navigator.canPop(context)) ...[
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52)),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Retour'),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ]),
          ),
        )),
      );
}

// Partage la page affichée (ou le site, depuis l’accueil).
class BoutonPartager extends StatelessWidget {
  const BoutonPartager({super.key});

  Future<void> partager(BuildContext context) async {
    final nom = ModalRoute.of(context)?.settings.name;
    final base = Uri.base;
    final lien = pagePour(nom) != null
        ? '${base.origin}${base.path}#$nom'
        : '${base.origin}${base.path}';
    final messages = ScaffoldMessenger.of(context);
    const texte = 'Regarde ça sur RépareToi :';
    final message = Uri.encodeComponent('$texte $lien');
    await showModalBottomSheet<void>(
      context: context,
      builder: (c) {
        Widget choix(IconData icone, String titre, VoidCallback action) =>
            ListTile(
              leading: Icon(icone),
              title: Text(titre),
              onTap: () {
                Navigator.pop(c);
                action();
              },
            );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              choix(
                  Icons.facebook,
                  'Facebook',
                  () => launchUrl(Uri.https('www.facebook.com',
                      '/sharer/sharer.php', {'u': lien}))),
              choix(
                  Icons.email,
                  'Courriel',
                  () => launchUrl(Uri.parse(
                      'mailto:?subject=RépareToi&body=$message'))),
              choix(Icons.sms, 'Texto (sur cellulaire)',
                  () => launchUrl(Uri.parse('sms:?&body=$message'))),
              choix(Icons.link, 'Copier le lien', () async {
                await Clipboard.setData(ClipboardData(text: lien));
                messages.showSnackBar(const SnackBar(
                    content: Text('Lien copié. Tu peux le coller.')));
              }),
            ]),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Center(
        child: FilledButton.tonalIcon(
          icon: const Icon(Icons.share),
          label: const Text('Partager'),
          onPressed: () => partager(context),
        ),
      );
}

// En haut de chaque page : revient directement à l’accueil.
class BoutonAccueil extends StatelessWidget {
  const BoutonAccueil({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: FilledButton.tonalIcon(
          icon: const Icon(Icons.home),
          label: const Text('Accueil'),
          onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
        ),
      );
}

class Accueil extends StatelessWidget {
  const Accueil({super.key});
  @override
  Widget build(BuildContext context) => ordinateur(context)
      ? const AccueilWeb()
      : Page('RépareToi', [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const BoutonStyle(),
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu),
            onSelected: (v) {
              if (v == 'qui') aller(context, const QuiSommesNous());
              if (v == 'joindre') aller(context, const Joindre());
              if (v == 'conf') aller(context, const Confidentialite());
              if (v == 'avis') aller(context, const DonnerAvis());
              if (v == 'contenu') aller(context, const ProposerContenu());
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'qui', child: Text('Qui sommes-nous ?')),
              PopupMenuItem(value: 'joindre', child: Text('Nous joindre')),
              PopupMenuItem(value: 'conf', child: Text('Confidentialité')),
              PopupMenuItem(value: 'avis', child: Text('Donner mon avis')),
              PopupMenuItem(
                  value: 'contenu', child: Text('Proposer du contenu')),
            ],
          ),
        ]),
        const AvisCellulaire(),
        const Bonjour(),
        const BandeauAnnonce(),
        const BoutonsCompte(),
        SelonMembre((membre) =>
            membre ? const EtatReseaux() : const SizedBox.shrink()),
        const BandeauTech(),
        const AlerteDemandes(),
        const MesMessages(),
        const AlerteSuivi(),
        const AlerteFactures(),
        const AlerteSatisfaction(),
        const AlerteRetours(),
        const AlerteAvis(),
        const SizedBox(height: 12),
        const InfosDuJour(),
        const Recherche(),
        const SizedBox(height: 12),
        const TuilesAccueil(),
        const SizedBox(height: 12),
        const CompteurPublic(),
        const CompteurRegles(),
        const Temoignages(),
        const AppuyerRepareToi(),
        const Commanditaires(),
        Center(
          child: OutlinedButton.icon(
              icon: const Icon(Icons.handshake),
              label: const Text('Devenir commanditaire'),
              onPressed: () => aller(context, const ProposerCommandite())),
        ),
      ]);
}

// Tuiles cachées quand le service de techniciens est éteint.
const tuilesTech = {
  'Nos techniciens', 'Demander de l’aide', 'Devenir technicien', //
  'Mes factures', 'Mes rendez-vous', 'Rapports et soumissions',
};

Widget grille(List<Widget> tuiles) => ValueListenableBuilder<bool>(
    valueListenable: serviceTech,
    builder: (context, actif, _) => grilleDe([
          for (final t in tuiles)
            if (actif || t is! Tuile || !tuilesTech.contains(t.nom)) t
        ]));

Widget grilleDe(List<Widget> tuiles) => LayoutBuilder(
      builder: (context, place) => GridView.extent(
        maxCrossAxisExtent: place.maxWidth < 280 ? 280 : 220,
        childAspectRatio: place.maxWidth < 280 ? 1.6 : 1,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        children: tuiles,
      ),
    );

const groupes = <String, List<Tuile>>{
  'J’ai un problème': [
    Tuile('Internet / Wi-Fi', Icons.wifi),
    Tuile('Imprimante', Icons.print),
    Tuile('Ordinateur lent', Icons.speed),
    Tuile('Virus / piratage', Icons.bug_report),
    Tuile('Installation', Icons.settings_input_component),
    Tuile('Top 10 Windows', Icons.window),
    Tuile('Mes demandes', Icons.history),
  ],
  'Outils': [
    Tuile('Test de vitesse', Icons.network_check),
    Tuile('C’est quoi mon ordi ?', Icons.info),
    Tuile('Trouver ma cartouche', Icons.format_color_fill),
    Tuile('Bloquer les pubs', Icons.block, page: BloquerPubs()),
    Tuile('Logiciels', Icons.download, page: Logiciels()),
  ],
  'Apprendre': [
    Tuile('Trucs et astuces', Icons.lightbulb),
    Tuile('Formation', Icons.school),
    Tuile('Conseils des techniciens', Icons.tips_and_updates),
  ],
};

class Groupe extends StatelessWidget {
  final String nom;
  const Groupe(this.nom, {super.key});
  @override
  Widget build(BuildContext context) => Page(nom, [grille(groupes[nom]!)]);
}

class Tuile extends StatelessWidget {
  final String nom;
  final IconData icone;
  final Widget? page;
  final int? rang; // pour varier les couleurs dans un menu
  const Tuile(this.nom, this.icone, {super.key, this.page, this.rang});

  @override
  Widget build(BuildContext context) =>
      Stack(fit: StackFit.expand, children: [
        carte(context),
        if (nouveautes.contains(nom))
          const Positioned(top: 8, right: 8, child: Nouveau()),
      ]);

  static const ordre = [
    'J’ai un problème', 'Outils', 'Apprendre', 'Protéger vos données',
    'Demander une solution', 'Nos techniciens', 'Demander de l’aide', //
  ];

  Widget carte(BuildContext context) {
    Theme.of(context); // se redessine quand le style change
    final couleurs = styleActuel().tuiles;
    final i = rang ?? ordre.indexOf(nom);
    final (fond, encre) = couleurs[(i < 0 ? nom.length : i) % couleurs.length];
    return Material(
        color: fond,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => aller(context,
              page ??
              (nom == 'Protéger vos données'
                  ? const Donnees()
                  : nom == 'Conseils des techniciens'
                  ? const Conseils()
                  : nom == 'Formation'
                  ? const Formation()
                  : nom == 'Demander de l’aide'
                  ? const Contact('Question générale')
                  : groupes.containsKey(nom)
                  ? Groupe(nom)
                  : nom == 'Trouver ma cartouche'
                  ? const Cartouche()
                  : nom == 'C’est quoi mon ordi ?'
                  ? const MonOrdi()
                  : nom == 'Test de vitesse'
                  ? const TestVitesse()
                  : nom == 'Mes demandes'
                  ? const MesDemandes()
                  : nom == 'Trucs et astuces'
                  ? const Astuces()
                  : nom == 'Top 10 Windows'
                      ? const TopWindows()
                      : Solutions(nom))),
          child: LayoutBuilder(
            builder: (context, place) => Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icone,
                      size: (place.maxWidth * 0.3).clamp(28.0, 56.0),
                      color: encre),
                  SizedBox(height: place.maxWidth < 150 ? 6 : 12),
                  Flexible(
                    child: Text(nom,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.fade,
                        style: TextStyle(
                            color: encre,
                            fontSize: place.maxWidth < 150 ? 12 : 14,
                            fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
  }
}

class Solution {
  final String titre, texte;
  final String? lien;
  const Solution(this.titre, this.texte, [this.lien]);
}

// Ajoute tes solutions ici. Les clés doivent être les mêmes que les services.
const solutions = <String, List<Solution>>{
  'Internet / Wi-Fi': [
    Solution('Plus d’Internet : pilote réseau',
        '1. Branche le cellulaire à l’ordinateur avec un câble USB.\n'
        '2. Sur Android, active le partage de connexion USB. Sous Windows, l’ordinateur peut alors avoir Internet même sans son pilote Wi-Fi.\n'
        '3. Lance Windows Update et regarde les mises à jour facultatives de pilotes.\n'
        'Attention aux données mobiles utilisées.'),
    Solution('Télécharger le pilote : Dell',
        '1. Sur le cellulaire, cherche le modèle exact de l’ordinateur et télécharge le pilote réseau pour ta version de Windows.\n'
        '2. Branche le téléphone, choisis Transfert de fichiers.\n'
        '3. Copie le fichier du dossier Téléchargements vers l’ordinateur, puis lance-le.',
        'https://www.dell.com/support'),
    Solution('Télécharger le pilote : HP',
        'Trouve le modèle exact, télécharge le pilote réseau, puis copie-le par USB (Transfert de fichiers).',
        'https://support.hp.com'),
    Solution('Télécharger le pilote : Lenovo',
        'Trouve le modèle exact, télécharge le pilote réseau, puis copie-le par USB (Transfert de fichiers).',
        'https://pcsupport.lenovo.com'),
    Solution('Redémarrer l’équipement',
        'Débranche le modem et le routeur 30 secondes. Rebranche le modem, puis le routeur, et attends 3 minutes.'),
    Solution('Comparer avec un autre appareil',
        'Si aucun appareil ne se connecte, vérifie auprès de ton fournisseur s’il y a une panne.'),
  ],
  'Imprimante': [
    Solution('Vérifier l’imprimante',
        'Regarde le papier, l’encre et les messages à l’écran, puis redémarre-la.'),
    Solution('Vider la file d’attente',
        'Annule les documents bloqués et vérifie que la bonne imprimante est choisie.'),
  ],
  'Ordinateur lent': [
    Solution('Vérifier le disque : HDD ou SSD ?',
        '1. Ouvre le Gestionnaire des tâches (Ctrl + Maj + Échap).\n'
        '2. Va dans Performance, puis clique sur Disque.\n'
        '3. Regarde le type : HDD (disque mécanique) ou SSD.\n'
        'Si c’est un HDD, on recommande de le remplacer par un SSD. Sauvegarde tes fichiers avant. Bruits de clic ou erreurs : sauvegarde l’essentiel tout de suite et appelle un technicien.'),
    Solution('Redémarrer et faire de la place',
        'Redémarre, ferme les programmes inutiles et garde 10 à 15 % du disque libre.'),
    Solution('Mettre à jour',
        'Installe les mises à jour du système, puis redémarre.'),
  ],
  'Virus / piratage': [
    Solution('Première analyse avec AdwCleaner (Windows)',
        'Gratuit, de Malwarebytes. Télécharge-le seulement du site officiel, lance l’analyse et vérifie les résultats avant de nettoyer. Il vise les publiciels et programmes indésirables, pas tous les virus.',
        'https://www.malwarebytes.com/adwcleaner/'),
    Solution('Analyse complète avec Sécurité Windows',
        'Ouvre Sécurité Windows, Protection contre les virus, Options d’analyse, puis lance une analyse complète.'),
    Solution('Argent ou mots de passe à risque ?',
        'Déconnecte l’appareil d’Internet. Depuis un autre appareil, change tes mots de passe et avise ta banque. Demande un technicien.'),
  ],
  'Installation': [
    Solution('Imprimante réseau avec câble (filaire)',
        '1. Installe l’encre et le papier, puis allume l’imprimante.\n'
        '2. Branche un câble réseau entre l’imprimante et ton routeur.\n'
        '3. Imprime la page de configuration réseau depuis le menu de l’imprimante et note son adresse IP.\n'
        '4. Sur l’ordinateur, branché au même réseau : Paramètres, Bluetooth et appareils, Imprimantes et scanners, Ajouter un appareil.\n'
        '5. Si elle n’apparaît pas, choisis Ajouter manuellement, l’ajout par adresse IP, puis entre l’adresse notée.\n'
        '6. Imprime une page de test.'),
    Solution('Imprimante réseau en Wi-Fi',
        '1. Allume l’imprimante et ouvre son menu Réseau ou Sans fil.\n'
        '2. Choisis l’assistant Wi-Fi, ton réseau, puis entre le mot de passe sur l’imprimante.\n'
        '3. Sans écran, suis l’application ou le guide du fabricant.\n'
        '4. Sur l’ordinateur, connecté au même réseau : Paramètres, Bluetooth et appareils, Imprimantes et scanners, Ajouter un appareil.\n'
        '5. Imprime une page de test.\n'
        'Le réseau invité empêche souvent l’ordinateur de voir l’imprimante.'),
    Solution('Vérifier les pilotes : pourquoi c’est important',
        'Un pilote permet à Windows de communiquer avec un appareil (Wi-Fi, son, écran, imprimante).\n\n'
        'Pourquoi c’est important : sans le bon pilote, un appareil peut ne pas fonctionner, perdre des fonctions (comme la numérisation), causer des plantages ou laisser une faille de sécurité.\n\n'
        'Vérifier :\n'
        '1. Clic droit sur Démarrer, puis Gestionnaire de périphériques.\n'
        '2. Cherche un triangle jaune ou un « Périphérique inconnu ».\n'
        '3. Aucun signe ne garantit pas que les pilotes sont à jour : ouvre aussi Windows Update et les mises à jour facultatives.\n'
        '4. S’il manque un pilote, prends-le sur le site du fabricant de l’ordinateur ou de l’appareil.\n\n'
        'Évite les programmes qui promettent de mettre à jour tous les pilotes.'),
    Solution('Se préparer',
        'Rassemble les câbles, les mots de passe et le guide du fabricant.'),
  ],
  'Formation': [
    Solution('Préciser ton besoin',
        'Note le logiciel ou l’appareil et ce que tu veux être capable de faire.'),
  ],
};

const astuces = <Solution>[
  Solution('Créer un bon mot de passe',
      '• Utilise une phrase de passe : au moins 4 mots sans lien entre eux, 15 caractères ou plus.\n'
      '• Un mot de passe différent pour chaque compte.\n'
      '• Évite les noms, les dates de naissance et les suites comme 1234.\n'
      '• Garde-les dans un gestionnaire (ex. Bitwarden, 1Password).\n'
      '• Active la vérification en deux étapes, surtout pour le courriel et la banque.'),
  Solution('Antivirus gratuit',
      '• Microsoft Defender : inclus dans Windows, suffisant pour la plupart des gens prudents.\n'
      '• Avast ou AVG gratuit : bons résultats en laboratoire en 2026, mais avec des offres payantes affichées.\n'
      'Installe un seul antivirus en temps réel.'),
  Solution('Antivirus payant',
      '• Bitdefender Total Security ou Norton 360.\n'
      '• Utile pour protéger plusieurs appareils ou avoir des extras (contrôle parental, VPN, sauvegarde).\n'
      '• Vérifie le prix au renouvellement, souvent plus élevé que la première année.'),
  Solution('Choisir son forfait Internet',
      'Vitesse de départ suggérée :\n'
      '• 1 ou 2 personnes, usage léger : environ 50 Mb/s.\n'
      '• Famille, vidéo et télétravail : 100 à 300 Mb/s.\n'
      '• Gros téléchargements, nombreux appareils : 500 Mb/s ou plus.\n'
      'Compare aussi la vitesse d’envoi, la limite de données, les frais d’équipement, la durée du contrat et le prix après la promotion.'),
  Solution('Sauvegarder ses fichiers',
      'Règle 3-2-1 : 3 copies, sur 2 supports différents, dont 1 hors de la maison (ex. nuage).'),
  Solution('Reconnaître une arnaque',
      'Méfie-toi de l’urgence, des liens inattendus et des faux « techniciens » qui appellent. Ne donne jamais un code de vérification.'),
];

class Astuces extends StatelessWidget {
  const Astuces({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: versionContenu,
      builder: (context, _, __) => Page('Trucs et astuces', [
        option(context, Icons.router, 'Choisir son routeur', const Routeur()),
        for (final a in fiches('Trucs et astuces'))
          Card(
            child: ExpansionTile(
              title: Text(a.titre),
              trailing:
                  nouveautes.contains(a.titre) ? const Nouveau() : null,
              expandedAlignment: Alignment.centerLeft,
              childrenPadding: const EdgeInsets.all(16),
              children: [
                Text(a.texte),
                if (a.titre == 'Choisir son forfait Internet')
                  const ChoixForfait(),
              ],
            ),
          ),
      ]));
}

// Chaque image : icône, choix à toucher, explication.
class Etape {
  final IconData icone;
  final String bouton, texte;
  const Etape(this.icone, this.bouton, this.texte);
}

const brancher = Etape(Icons.usb, 'Câble USB',
    'Branche le cellulaire à l’ordinateur et déverrouille l’écran.');

const fichiers = [
  brancher,
  Etape(Icons.notifications, 'Notification USB',
      'Glisse du haut de l’écran et touche la notification USB.'),
  Etape(Icons.folder_copy, 'Transfert de fichiers',
      'Choisis Transfert de fichiers.'),
  Etape(Icons.computer, 'Téléchargements',
      'Sur l’ordinateur, ouvre l’Explorateur, puis le téléphone, puis Download. Copie le fichier sur le Bureau.'),
];

const visuels = <String, List<Etape>>{
  'Plus d’Internet : pilote réseau': [
    brancher,
    Etape(Icons.settings, 'Paramètres',
        'Ouvre Paramètres, puis Réseau et Internet (ou Connexions).'),
    Etape(Icons.usb, 'Partage de connexion USB',
        'Active le partage de connexion USB.'),
    Etape(Icons.system_update, 'Windows Update',
        'Sur l’ordinateur, recherche les mises à jour.'),
  ],
  'Télécharger le pilote : Dell': fichiers,
  'Télécharger le pilote : HP': fichiers,
  'Télécharger le pilote : Lenovo': fichiers,
  'Redémarrer l’équipement': [
    Etape(Icons.power_off, 'Débrancher',
        'Débranche le modem et le routeur 30 secondes.'),
    Etape(Icons.router, 'Modem', 'Rebranche le modem en premier.'),
    Etape(Icons.wifi, 'Routeur', 'Rebranche le routeur et attends 3 minutes.'),
  ],
};

class EnImages extends StatelessWidget {
  final String titre;
  final List<Etape> etapes;
  const EnImages(this.titre, this.etapes, {super.key});

  @override
  Widget build(BuildContext context) => Page(titre, [
        for (var i = 0; i < etapes.length; i++) ...[
          Center(
            child: Container(
              width: 200,
              height: 270,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF111936),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFF00E5FF), width: 3),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Icon(etapes[i].icone,
                      size: 90, color: const Color(0xFF00E5FF)),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(etapes[i].bouton,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white)),
                  ),
                  const Icon(Icons.touch_app, size: 36, color: Colors.white),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
            child: Text('${i + 1}. ${etapes[i].texte}',
                textAlign: TextAlign.center),
          ),
        ],
      ]);
}

class Solutions extends StatelessWidget {
  final String service;
  const Solutions(this.service, {super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: versionContenu,
      builder: (context, _, __) => Page(service, [
        const Text(
            'Essaie ceci d’abord. Odeur de brûlé ou batterie gonflée : arrête, et débranche seulement si c’est sans danger. Fumée ou feu : sors et compose le 911.'),
        const SizedBox(height: 12),
        DejaRegle(service),
        if (service == 'Internet / Wi-Fi')
          option(context, Icons.vpn_lock, 'Un VPN peut ralentir la connexion',
              const Formation(vpn: true)),
        if (service == 'Internet / Wi-Fi')
          option(context, Icons.router, 'Mon routeur limite-t-il ma vitesse ?',
              const Routeur()),
        if (service == 'Imprimante')
          option(context, Icons.format_color_fill, 'Trouver ma cartouche',
              const Cartouche()),
        for (final x in fiches(service))
          Card(
            child: ExpansionTile(
              title: Text(x.titre),
              onExpansionChanged: (ouvert) {
                if (ouvert) essais.putIfAbsent(service, () => {}).add(x.titre);
              },
              childrenPadding: const EdgeInsets.all(16),
              children: [
                Text(x.texte),
                if (visuels[x.titre] != null)
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.image),
                    label: const Text('Voir en images'),
                    onPressed: () =>
                        aller(context, EnImages(x.titre, visuels[x.titre]!)),
                  ),
                if (x.lien != null) ...[
                  const SizedBox(height: 8),
                  SelectableText(x.lien!),
                  FilledButton.tonal(
                    onPressed: () => ouvrirLien(context, x.lien!),
                    child: const Text('Ouvrir le site'),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.copy),
                    label: const Text('Copier le lien'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: x.lien!));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Lien copié')));
                    },
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () async {
            await enregistrer(service, 'Réglé');
            compterRegle();
            if (context.mounted) {
              await proposerPartage(context, messageRegle(service));
            }
            if (context.mounted) {
              Navigator.popUntil(context, (r) => r.isFirst);
            }
          },
          child: const Text('C’est réglé'),
        ),
        const SizedBox(height: 8),
        SiTech(
            child: OutlinedButton(
          onPressed: () => aller(context, Contact(service)),
          child: const Text('Trouver un technicien'),
        )),
      ]));
}

const courriel = 'service@rslinformatique.ca';

Future<void> ecrire(String sujet, String corps) => launchUrl(Uri.parse(
    'mailto:$courriel?subject=${Uri.encodeComponent(sujet)}'
    '&body=${Uri.encodeComponent(corps)}'));

class Formulaire extends StatefulWidget {
  final String service, description;
  final String? tech, techNom; // technicien demandé sur sa fiche
  const Formulaire(this.service,
      {this.description = '', this.tech, this.techNom, super.key});
  @override
  State<Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends State<Formulaire> {
  final nom = TextEditingController();
  final email = TextEditingController();
  final telephone = TextEditingController();
  late final texte = TextEditingController(text: widget.description);
  bool surPlace = false, accord = false, enCours = false, envoye = false;
  String numeroEnvoye = '';
  String erreur = '';
  String moyen = 'Courriel';
  final facebook = TextEditingController();

  String get coordonnee => switch (moyen) {
        'Courriel' => email.text.trim(),
        'Texto' || 'Appel' => telephone.text.trim(),
        'Facebook' => facebook.text.trim(),
        _ => 'clavardage sur le site',
      };

  bool get coordonneeValide => switch (moyen) {
        'Courriel' => email.text.contains('@'),
        'Texto' || 'Appel' =>
          telephone.text.replaceAll(RegExp(r'\D'), '').length >= 10,
        'Facebook' => facebook.text.trim().isNotEmpty,
        _ => true,
      };

  @override
  void dispose() {
    for (final c in [nom, email, telephone, texte, facebook]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> envoyer() async {
    if (nom.text.trim().isEmpty ||
        !coordonneeValide ||
        texte.text.trim().isEmpty ||
        !accord) {
      setState(() => erreur =
          'Remplis ton nom, le moyen de contact choisi, la description et coche la case.');
      return;
    }
    setState(() {
      enCours = true;
      erreur = '';
    });
    // 1. La demande va dans la base (section « Demandes en cours »).
    final dansBase = await sauverDemande(widget.service, texte.text.trim(), {
      'nom': nom.text.trim(),
      'contact': '$moyen : $coordonnee',
      'type': surPlace ? 'sur place' : 'à distance',
      'moyen': moyen,
      'solutions': (essais[widget.service] ?? <String>{}).join(', '),
      if (widget.tech != null) 'techDemande': widget.tech!,
      if (widget.tech != null) 'techDemandeNom': widget.techNom ?? '',
    });
    // 2. Une copie part par courriel avec Netlify.
    var parCourriel = false;
    try {
      final r = await http.post(Uri.base.resolve('/__forms.html'), body: {
        'form-name': 'demande',
        'nom': nom.text,
        'email': email.text,
        'telephone': telephone.text,
        'service': widget.service,
        'type': '${dansBase ? '$dernierTicket · ' : ''}'
            '${widget.tech == null ? '' : 'technicien demandé : ${widget.techNom} · '}'
            '${surPlace ? 'sur place' : 'à distance'} · '
            'contact : $moyen ($coordonnee)',
        'description': texte.text,
        'solutions': (essais[widget.service] ?? <String>{}).join(', '),
      }).timeout(const Duration(seconds: 20));
      parCourriel = r.statusCode == 200;
    } catch (e) {
      debugPrint('Courriel : $e');
    }
    // 3. Pour le clavardage, la demande ouvre la conversation.
    if (moyen == 'Chat' && dansBase) {
      try {
        final uid = FirebaseAuth.instance.currentUser!.uid;
        final t = 'Demande de ${nom.text.trim()} : ${texte.text.trim()}';
        await base('chats/$uid/messages').push().set({
        'date': ServerValue.timestamp,
          'texte': t.length > 1000 ? t.substring(0, 1000) : t,
          'de': 'client',
        });
      } catch (e) {
        debugPrint('Clavardage : $e');
      }
    }
    if (dansBase || parCourriel) {
      await enregistrer(widget.service, 'Demande envoyée', texte.text);
    }
    if (!mounted) return;
    setState(() {
      enCours = false;
      numeroEnvoye = dansBase ? dernierTicket : '';
      envoye = dansBase || parCourriel;
      if (!envoye) {
        erreur = 'La demande n’a pas été envoyée. Réessaie ou écris à $courriel.';
      }
    });
  }

  Widget champ(TextEditingController c, String titre, [int lignes = 1]) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          maxLines: lignes,
          decoration: InputDecoration(
              labelText: titre, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) => SiTech(
      sinon: const PasEncore(),
      child: Builder(builder: contenuTech));

  Widget contenuTech(BuildContext context) => Membres(
      () => Page(
      'Demander de l’aide',
      envoye
          ? [
              const Icon(Icons.check_circle, size: 80, color: Colors.green),
              const Text(
                  'Ta demande est envoyée à l’équipe RépareToi. Nous te contacterons pour fixer un rendez-vous.',
                  textAlign: TextAlign.center),
              if (numeroEnvoye.isNotEmpty)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.confirmation_number),
                    title: SelectableText('Ticket $numeroEnvoye'),
                    subtitle: const Text(
                        'Garde ce numéro. Suis-le dans « Statut de ma demande ». '
                        'Si ton courriel est validé, une confirmation peut t’être envoyée.'),
                  ),
                ),
              if (moyen == 'Chat' &&
                  firebaseOk &&
                  FirebaseAuth.instance.currentUser != null)
                FilledButton.tonal(
                  onPressed: () => aller(context,
                      Clavardage(FirebaseAuth.instance.currentUser!.uid)),
                  child: const Text('Ouvrir le clavardage'),
                ),
              if (moyen == 'Facebook') ...[
                const Text(
                    'Écris-nous un court message sur Facebook pour qu’on puisse te répondre.',
                    textAlign: TextAlign.center),
                FilledButton.tonal(
                  onPressed: () => ouvrirLien(context, facebookRsl),
                  child: const Text('Ouvrir notre page Facebook'),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () =>
                    Navigator.popUntil(context, (r) => r.isFirst),
                child: const Text('Retour à l’accueil'),
              ),
            ]
          : [
              if (widget.tech != null)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.engineering),
                    title: Text('Technicien demandé : ${widget.techNom}'),
                    subtitle: const Text(
                        'S’il n’est pas disponible, l’équipe te proposera une autre personne.'),
                  ),
                ),
              champ(nom, 'Ton nom'),
              const Text('Comment veux-tu qu’on te contacte ?'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in [
                  'Courriel',
                  'Facebook',
                  if (firebaseOk) 'Chat',
                  'Texto',
                  'Appel'
                ])
                  ChoiceChip(
                    label: Text(m),
                    selected: moyen == m,
                    onSelected: (_) => setState(() => moyen = m),
                  ),
              ]),
              const SizedBox(height: 12),
              if (moyen == 'Courriel') champ(email, 'Ton courriel'),
              if (moyen == 'Texto' || moyen == 'Appel')
                champ(telephone, 'Ton numéro de téléphone'),
              if (moyen == 'Facebook') champ(facebook, 'Ton nom sur Facebook'),
              if (moyen == 'Chat')
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                      'La réponse arrivera dans le clavardage, sur ce même appareil et ce même navigateur.'),
                ),
              champ(texte, 'Décris ton problème (aucun mot de passe)', 4),
              SwitchListTile(
                title: const Text('Technicien sur place'),
                subtitle:
                    Text(surPlace ? 'Visite chez toi' : 'Aide à distance'),
                value: surPlace,
                onChanged: (v) => setState(() => surPlace = v),
              ),
              CheckboxListTile(
                title: const Text(
                    'J’accepte que RSL Informatique utilise ces renseignements pour répondre à ma demande.'),
                value: accord,
                onChanged: (v) => setState(() => accord = v ?? false),
              ),
              Text(erreur, style: const TextStyle(color: Colors.deepOrange)),
              FilledButton(
                onPressed: enCours ? null : envoyer,
                child: Text(enCours ? 'Envoi…' : 'Envoyer ma demande'),
              ),
            ]));
}

class Cartouche extends StatefulWidget {
  const Cartouche({super.key});
  @override
  State<Cartouche> createState() => _CartoucheState();
}

class _CartoucheState extends State<Cartouche> {
  final modele = TextEditingController();
  bool parImprimante = true;

  @override
  void dispose() {
    modele.dispose();
    super.dispose();
  }

  Future<void> copier(String lien) async {
    await Clipboard.setData(ClipboardData(text: lien));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Lien copié')));
  }

  @override
  Widget build(BuildContext context) {
    final m = modele.text.trim();
    final q = parImprimante
        ? 'cartouche pour imprimante $m'
        : 'cartouche $m';
    final liens = {
      'Amazon.ca': Uri.https('www.amazon.ca', '/s', {'k': q}).toString(),
      'Recherche Google':
          Uri.https('www.google.com', '/search', {'q': q}).toString(),
    };
    return Page('Trouver ma cartouche', [
      SwitchListTile(
        title: Text(parImprimante
            ? 'Je connais le modèle d’imprimante'
            : 'Je connais le numéro de cartouche'),
        value: parImprimante,
        onChanged: (v) => setState(() => parImprimante = v),
      ),
      TextField(
        controller: modele,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: parImprimante
              ? 'Marque et modèle de l’imprimante'
              : 'Marque et numéro de la cartouche',
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      if (m.isNotEmpty)
        for (final l in liens.entries)
          Card(
            child: ListTile(
              title: Text(l.key),
              subtitle: const Text('Toucher pour ouvrir'),
              onTap: () => ouvrirLien(context, l.value),
              trailing: IconButton(
                icon: const Icon(Icons.copy),
                tooltip: 'Copier le lien',
                onPressed: () => copier(l.value),
              ),
            ),
          ),
      const Card(
        child: ListTile(
          leading: Icon(Icons.photo_camera),
          title: Text('Tu as seulement une photo ?'),
          subtitle: Text(
              'Photographie l’étiquette du modèle, ouvre la photo dans Google Lens, puis recopie le modèle ci-dessus.'),
        ),
      ),
      const Text(
          'Avant de commander, vérifie que ton modèle d’imprimante figure dans la liste de compatibilité.'),
    ]);
  }
}

const topWindows = <Solution>[
  Solution('1. Pourquoi mon ordinateur est-il lent ?',
      'Redémarre. Ouvre le Gestionnaire des tâches (Ctrl + Maj + Échap) pour voir ce qui consomme. Dans Performance, Disque, vérifie le type : un HDD devrait être remplacé par un SSD. Désactive les applications inutiles au démarrage.'),
  Solution('2. Pourquoi la mise à jour Windows échoue-t-elle ?',
      'Libère de l’espace, redémarre et réessaie. Lance ensuite l’utilitaire de résolution des problèmes de Windows Update.'),
  Solution('3. Que faire avec un écran bleu ?',
      'Note le code d’arrêt. Débranche les appareils récemment ajoutés et installe les mises à jour. Si ça revient, sauvegarde tes fichiers et appelle un technicien.'),
  Solution('4. Pourquoi Windows ne démarre-t-il pas ?',
      'Débranche les clés USB. Essaie la réparation du démarrage dans l’environnement de récupération. Une clé de récupération BitLocker peut être demandée. Ne réinitialise pas sans sauvegarde.'),
  Solution('5. Pourquoi le Wi-Fi ne fonctionne-t-il pas ?',
      'Désactive le mode avion, redémarre le modem et l’ordinateur, puis oublie le réseau et reconnecte-toi.'),
  Solution('6. Pourquoi n’ai-je plus de son ?',
      'Vérifie le volume et la sortie audio dans Paramètres, Système, Son. Redémarre et mets à jour le pilote audio.'),
  Solution('7. Pourquoi mon imprimante n’imprime-t-elle pas ?',
      'Vérifie le câble ou le Wi-Fi, vide la file d’attente et redémarre l’imprimante et l’ordinateur.'),
  Solution('8. Comment libérer de l’espace ?',
      'Paramètres, Système, Stockage. Vérifie les fichiers temporaires avant de les supprimer et désinstalle les programmes inutiles.'),
  Solution('9. Comment réparer des fichiers Windows endommagés ?',
      'Ouvre Terminal en administrateur. Lance DISM /Online /Cleanup-Image /RestoreHealth, puis sfc /scannow. Redémarre.'),
  Solution('10. J’ai Windows 10 : que faire ?',
      'La prise en charge habituelle est terminée depuis le 14 octobre 2025. Passe à Windows 11 si ton PC est compatible. Sinon, inscris-le aux mises à jour de sécurité prolongées (ESU), offertes jusqu’au 12 octobre 2027 aux appareils admissibles.'),
];

class TopWindows extends StatelessWidget {
  const TopWindows({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: versionContenu,
      builder: (context, _, __) => Page('Top 10 Windows', [
        for (final q in fiches('Top 10 Windows'))
          Card(
            child: ExpansionTile(
              title: Text(q.titre),
              childrenPadding: const EdgeInsets.all(16),
              children: [Text(q.texte)],
            ),
          ),
        const SizedBox(height: 16),
        SiTech(
            child: OutlinedButton(
          onPressed: () =>
              aller(context, const Contact('Problème Windows')),
          child: const Text('Trouver un technicien'),
        )),
      ]));
}

const cle = 'historique';
final essais = <String, Set<String>>{};

Future<List<Map<String, dynamic>>> lireHistorique() async {
  final p = await SharedPreferences.getInstance();
  return (p.getStringList(cle) ?? [])
      .map((e) => jsonDecode(e) as Map<String, dynamic>)
      .toList();
}

Future<void> enregistrer(String service, String resultat,
    [String note = '']) async {
  final d = DateTime.now();
  final entree = jsonEncode({
    'date': '${d.day}/${d.month}/${d.year}',
    'service': service,
    'resultat': resultat,
    'note': note,
    'essais': (essais.remove(service) ?? <String>{}).join(', '),
  });
  final p = await SharedPreferences.getInstance();
  await p.setStringList(cle, [entree, ...?p.getStringList(cle)]);
}

class DejaRegle extends StatelessWidget {
  final String service;
  const DejaRegle(this.service, {super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: lireHistorique(),
        builder: (context, snap) {
          for (final e in snap.data ?? <Map<String, dynamic>>[]) {
            if (e['service'] == service &&
                e['resultat'] == 'Réglé' &&
                '${e['essais']}'.isNotEmpty) {
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.history),
                  title: const Text('Tu as déjà réglé ce type de problème'),
                  subtitle: Text('Consulté le ${e['date']} : ${e['essais']}'),
                ),
              );
            }
          }
          return const SizedBox.shrink();
        },
      );
}

class MesDemandes extends StatefulWidget {
  const MesDemandes({super.key});
  @override
  State<MesDemandes> createState() => _MesDemandesState();
}

class _MesDemandesState extends State<MesDemandes> {
  late Future<List<Map<String, dynamic>>> liste = lireHistorique();

  Future<void> effacer() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(cle);
    if (mounted) setState(() => liste = lireHistorique());
  }

  @override
  Widget build(BuildContext context) => Page('Mes demandes', [
        FutureBuilder(
          future: liste,
          builder: (context, snap) {
            final d = snap.data ?? [];
            if (d.isEmpty) return const Text('Aucune demande pour le moment.');
            return Column(children: [
              for (final e in d)
                Card(
                  child: ListTile(
                    title: Text('${e['service']} : ${e['resultat']}'),
                    subtitle: Text([
                      '${e['date']}',
                      if ('${e['note']}'.isNotEmpty) '${e['note']}',
                      if ('${e['essais']}'.isNotEmpty)
                        'Consulté : ${e['essais']}',
                    ].join('\n')),
                  ),
                ),
              TextButton.icon(
                icon: const Icon(Icons.delete),
                label: const Text('Effacer mon historique'),
                onPressed: () => showDialog(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Effacer tout l’historique ?'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(c),
                          child: const Text('Annuler')),
                      TextButton(
                          onPressed: () {
                            Navigator.pop(c);
                            effacer();
                          },
                          child: const Text('Effacer')),
                    ],
                  ),
                ),
              ),
            ]);
          },
        ),
      ]);
}

class TestVitesse extends StatefulWidget {
  const TestVitesse({super.key});
  @override
  State<TestVitesse> createState() => _TestVitesseState();
}

class _TestVitesseState extends State<TestVitesse> {
  String resultat = '';
  bool enCours = false;
  String reseau = '';

  static const serveur = 'https://speed.cloudflare.com';

  // Plusieurs téléchargements en même temps : un seul ne remplit pas
  // une connexion rapide. Les 2 premières secondes (démarrage) sont ignorées.
  Future<double> recevoir(http.Client client, bool complet) async {
    final duree = Duration(seconds: complet ? 12 : 6);
    final maximum = complet ? 2000000000 : 25000000;
    final t = Stopwatch()..start();
    var total = 0, debut = 0, tDebut = 0;
    final affichage = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted && tDebut > 0 && t.elapsedMicroseconds > tDebut) {
        final v = (total - debut) * 8 / (t.elapsedMicroseconds - tDebut);
        setState(() =>
            resultat = 'Téléchargement : ${v.toStringAsFixed(0)} Mb/s…');
      }
    });
    bool continuer() => t.elapsed < duree && total < maximum;
    Future<void> flux() async {
      try {
        while (continuer()) {
          final rep = await client
              .send(http.Request(
                  'GET', Uri.parse('$serveur/__down?bytes=25000000')))
              .timeout(const Duration(seconds: 15));
          if (rep.statusCode != 200) return;
          await for (final bloc
              in rep.stream.timeout(const Duration(seconds: 15))) {
            total += bloc.length;
            if (complet && tDebut == 0 && t.elapsed.inSeconds >= 2) {
              debut = total;
              tDebut = t.elapsedMicroseconds;
            }
            if (!continuer()) break;
          }
        }
      } catch (_) {
        // Ce flux s’arrête ; les autres continuent.
      }
    }

    try {
      await Future.wait([for (var i = 0; i < (complet ? 6 : 4); i++) flux()]);
    } finally {
      affichage.cancel();
    }
    final temps = t.elapsedMicroseconds - tDebut;
    if (total - debut <= 0 || temps <= 0) throw Exception('réception');
    return (total - debut) * 8 / temps;
  }

  Future<double> expedier(http.Client client, bool complet) async {
    final t = Stopwatch()..start();
    final duree = Duration(seconds: complet ? 8 : 3);
    var total = 0;
    Future<void> flux() async {
      var taille = 250000;
      while (t.elapsed < duree && (complet || total < 5000000)) {
        final avant = t.elapsedMilliseconds;
        final rep = await client
            .post(Uri.parse('$serveur/__up'),
                headers: {'content-type': 'text/plain'},
                body: Uint8List(taille))
            .timeout(const Duration(seconds: 30));
        if (rep.statusCode != 200) return;
        total += taille;
        // Envois plus gros si la connexion est rapide.
        if (t.elapsedMilliseconds - avant < 1000 && taille < 8000000) {
          taille *= 2;
        }
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) flux()]);
    if (total == 0) throw Exception('envoi');
    return total * 8 / t.elapsedMicroseconds;
  }

  String fournisseur = '';
  String note = '';

  // Membre connecté : le résultat est ajouté à son compte.
  Future<void> enregistrer(
      double reception, double envoi, int delai, bool complet) async {
    final uid = monUid();
    if (uid == null) return;
    final appareil = defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS
        ? 'Cellulaire ou tablette'
        : 'Ordinateur';
    var texte = 'Résultat ajouté à ton compte. Les techniciens peuvent le voir.';
    try {
      await base('dossier/$uid/vitesse').push().set({
        'date': ServerValue.timestamp,
        'reception': double.parse(reception.toStringAsFixed(1)),
        'envoi': double.parse(envoi.toStringAsFixed(1)),
        'delai': delai,
        'test': complet ? 'Complet' : 'Léger',
        'appareil': appareil,
        if (fournisseur.isNotEmpty) 'fournisseur': fournisseur,
      });
    } catch (_) {
      texte = 'Le résultat n’a pas pu être ajouté à ton compte.';
    }
    if (mounted) setState(() => note = texte);
  }

  Future<void> tester(bool complet) async {
    setState(() {
      enCours = true;
      resultat = '';
      note = '';
      fournisseur = '';
    });
    final client = http.Client();
    try {
      try {
        final rep = await client
            .get(Uri.parse('https://ipwho.is/'))
            .timeout(const Duration(seconds: 10));
        final j = jsonDecode(utf8.decode(rep.bodyBytes));
        if (j['success'] != true) throw Exception('ip');
        fournisseur = '${j['connection']?['isp'] ?? ''}';
        if (fournisseur.length > 100) {
          fournisseur = fournisseur.substring(0, 100);
        }
        reseau = 'Adresse IP : ${j['ip']}\n'
            'Fournisseur : ${j['connection']?['isp'] ?? 'inconnu'}';
      } catch (_) {
        reseau = 'Adresse IP et fournisseur non disponibles.';
      }
      if (mounted) setState(() {});
      final t = Stopwatch()..start();
      await client
          .get(Uri.parse('$serveur/__down?bytes=0'))
          .timeout(const Duration(seconds: 15));
      final delai = t.elapsedMilliseconds;
      final reception = await recevoir(client, complet);
      if (mounted) {
        setState(() => resultat =
            'Téléchargement : ${reception.toStringAsFixed(0)} Mb/s\nEnvoi en cours…');
      }
      final envoi = await expedier(client, complet);

      if (!mounted) return;
      setState(() => resultat =
          'Téléchargement : ${reception.toStringAsFixed(1)} Mb/s\n'
          'Envoi : ${envoi.toStringAsFixed(1)} Mb/s\n'
          'Temps de réponse : environ $delai ms');
      await enregistrer(reception, envoi, delai, complet);
    } catch (_) {
      if (mounted) {
        setState(() => resultat =
            'Le test a échoué. Vérifie ta connexion et réessaie.');
      }
    } finally {
      client.close();
      if (mounted) setState(() => enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) => Page('Test de vitesse', [
        Icon(Icons.speed, size: 100, color: styleActuel().accent),
        SelectableText(reseau, textAlign: TextAlign.center),
        const Text('Avec un VPN, l’adresse et le fournisseur sont ceux du VPN.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
        if (enCours) const LinearProgressIndicator(),
        Text(resultat,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall),
        if (note.isNotEmpty) Text(note, textAlign: TextAlign.center),
        SelonMembre((membre) {
          final uid = monUid();
          return uid == null
              ? const SizedBox.shrink()
              : TextButton.icon(
                  icon: const Icon(Icons.history),
                  label: const Text('Voir mes tests de vitesse'),
                  onPressed: () => aller(context, TestsVitesse(uid)),
                );
        }),
        const SizedBox(height: 16),
        const Text(
            'Test complet : sur une connexion rapide, il peut utiliser plus de 1 Go. Ne l’utilise pas sur les données cellulaires.',
            textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: enCours ? null : () => tester(true),
          child: const Text('Test complet (câble ou Wi-Fi)'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: enCours ? null : () => tester(false),
          child: const Text('Test léger (environ 30 Mo, moins précis)'),
        ),
        const SizedBox(height: 16),
        const Text(
            'Pour vérifier un forfait de 1 Gb/s : branche l’ordinateur au routeur avec un câble, ferme les autres téléchargements et refais le test. En Wi-Fi, le résultat est souvent bien plus bas.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12)),
      ]);
}

String texteTest(DataSnapshot t) {
  final v = t.child('date').value;
  var quand = '';
  if (v is int) {
    final d = DateTime.fromMillisecondsSinceEpoch(v);
    String n(int x) => x.toString().padLeft(2, '0');
    quand = '${d.year}-${n(d.month)}-${n(d.day)} à ${d.hour} h ${n(d.minute)}';
  }
  final fournisseur = '${t.child('fournisseur').value ?? ''}';
  return '$quand\n'
      'Téléchargement : ${t.child('reception').value} Mb/s · '
      'Envoi : ${t.child('envoi').value} Mb/s · '
      'Réponse : ${t.child('delai').value} ms\n'
      'Test ${'${t.child('test').value}'.toLowerCase()} · ${t.child('appareil').value}'
      '${fournisseur.isEmpty ? '' : ' · $fournisseur'}';
}

// Les 20 derniers tests d’un membre, le plus récent en haut.
class TestsVitesse extends StatefulWidget {
  final String uid;
  const TestsVitesse(this.uid, {super.key});
  @override
  State<TestsVitesse> createState() => _TestsVitesseState();
}

class _TestsVitesseState extends State<TestsVitesse> {
  late final flux = base('dossier/${widget.uid}/vitesse').limitToLast(20).onValue;

  @override
  Widget build(BuildContext context) => Page('Tests de vitesse', [
        StreamBuilder(
          stream: flux,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste =
                snap.data!.snapshot.children.toList().reversed.toList();
            if (liste.isEmpty) {
              return const Text('Aucun test enregistré pour le moment.');
            }
            return Column(children: [
              for (final t in liste)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.network_check),
                    title: Text(texteTest(t)),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

// Sur un ticket : le test le plus récent du client.
class DernierTest extends StatefulWidget {
  final String uid;
  const DernierTest(this.uid, {super.key});
  @override
  State<DernierTest> createState() => _DernierTestState();
}

class _DernierTestState extends State<DernierTest> {
  late final flux = base('dossier/${widget.uid}/vitesse').limitToLast(1).onValue;

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: flux,
        builder: (context, snap) {
          final liste = snap.data?.snapshot.children.toList() ?? [];
          if (liste.isEmpty) return const SizedBox.shrink();
          return Card(
            child: ListTile(
              leading: const Icon(Icons.network_check),
              title: const Text('Dernier test de vitesse du client'),
              subtitle: Text(texteTest(liste.last)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => aller(context, TestsVitesse(widget.uid)),
            ),
          );
        },
      );
}

class MonOrdi extends StatefulWidget {
  const MonOrdi({super.key});
  @override
  State<MonOrdi> createState() => _MonOrdiState();
}

class _MonOrdiState extends State<MonOrdi> {
  String code = '', message = '';

  @override
  void initState() {
    super.initState();
    noterClient();
  }

  // Nom et courriel visibles par l'équipe à côté des specs.
  Future<void> noterClient() async {
    final uid = monUid();
    if (uid == null) return;
    try {
      final p = await base('users/$uid').get();
      await base('dossier/$uid/profil').set({
        'nom': '${p.child('nom').value ?? ''}',
        'courriel': FirebaseAuth.instance.currentUser?.email ?? '',
      });
    } catch (_) {}
  }

  Future<void> copierCode() async {
    // Sans caractères ambigus (0, O, 1, I).
    const lettres = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final hasard = Random.secure();
    final nouveau =
        List.generate(8, (_) => lettres[hasard.nextInt(lettres.length)]).join();
    await tenter(context, () async {
      await base('codes/$nouveau').set({
        'uid': monUid(),
        'expire': DateTime.now().millisecondsSinceEpoch + 1800000,
      });
      if (!mounted) return;
      setState(() {
        code = 'RT-$nouveau';
        message = 'Code valide 30 minutes, une seule fois.';
      });
      await Clipboard.setData(ClipboardData(text: code));
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = monUid();
    return Page('C’est quoi mon ordi ?', [
      if (uid == null) ...[
        const Text(
            'Connecte-toi pour enregistrer les informations de ton ordinateur dans ton compte.'),
        FilledButton(
            onPressed: () => aller(context, const Compte()),
            child: const Text('Connexion')),
      ] else ...[
        const Text('Sur l’ordinateur Windows à analyser :\n\n'
            '1. Télécharge l’outil.\n'
            '2. Fais un clic droit sur le fichier, puis « Extraire tout ».\n'
            '3. Copie ton code ci-dessous.\n'
            '4. Double-clique sur « Lancer ». L’envoi se fait tout seul.\n\n'
            'Envoyé : marque et modèle, Windows, processeur, mémoire, carte graphique, disques et espace libre. Aucun fichier ni mot de passe.'),
        const SizedBox(height: 12),
        FilledButton.icon(
            icon: const Icon(Icons.download),
            label: const Text('Télécharger l’outil'),
            onPressed: () =>
                launchUrl(Uri.base.resolve('RepareToi-MonOrdi.zip'))),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
            icon: const Icon(Icons.copy),
            label: const Text('Copier mon code'),
            onPressed: copierCode),
        if (code.isNotEmpty)
          SelectableText(code,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24)),
        if (message.isNotEmpty) Text(message, textAlign: TextAlign.center),
        const Divider(height: 32),
        const Text('Mes ordinateurs', style: TextStyle(fontSize: 18)),
        ListeOrdis(uid),
      ],
      const SizedBox(height: 16),
      const ExpansionTile(
          title: Text('Sans l’outil (vérification à la main)'),
          childrenPadding: EdgeInsets.all(16),
          children: [
            Text('Processeur et mémoire : Paramètres, Système, À propos.\n'
                'Espace libre : Paramètres, Système, Stockage.\n'
                'Type de disque : Ctrl + Maj + Échap, Performance, Disque.'),
          ]),
      SiTech(
          child: OutlinedButton(
        onPressed: () =>
            aller(context, const Contact('C’est quoi mon ordi ?')),
        child: const Text('Demander de l’aide'),
      )),
    ]);
  }
}

class ListeOrdis extends StatelessWidget {
  final String uid;
  const ListeOrdis(this.uid, {super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: base('dossier/$uid/ordis').onValue,
        builder: (context, snap) {
          if (snap.hasError) return const Text('Accès refusé.');
          if (!snap.hasData) return const LinearProgressIndicator();
          int date(DataSnapshot d) {
            final v = d.child('date').value;
            return v is int ? v : 0;
          }

          final liste = snap.data!.snapshot.children.toList()
            ..sort((a, b) => date(b).compareTo(date(a)));
          if (liste.isEmpty) return const Text('Aucun ordinateur enregistré.');
          return Column(children: [
            for (final d in liste)
              Card(
                key: ValueKey(d.key),
                child: ExpansionTile(
                  leading: const Icon(Icons.computer),
                  title: Text(valeur(d, 'ordinateur')),
                  subtitle: Text(
                      '${jourTexte(DateTime.fromMillisecondsSinceEpoch(date(d)))} · ${valeur(d, 'statut')}'),
                  childrenPadding: const EdgeInsets.all(12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText('Windows : ${valeur(d, 'windows')}\n'
                        'Processeur : ${valeur(d, 'processeur')}\n'
                        'Mémoire : ${valeur(d, 'memoire')}\n'
                        'Carte graphique : ${valeur(d, 'graphique')}\n'
                        'Disques : ${valeur(d, 'disques')}\n'
                        'Lecteur C: : ${valeur(d, 'lecteur')}'),
                    if (uid == monUid())
                      TextButton.icon(
                          icon: const Icon(Icons.delete),
                          label: const Text('Supprimer'),
                          onPressed: () =>
                              tenter(context, () => d.ref.remove())),
                  ],
                ),
              ),
          ]);
        },
      );
}

class OrdisClient extends StatelessWidget {
  final String uid;
  const OrdisClient(this.uid, {super.key});
  @override
  Widget build(BuildContext context) =>
      Page('Ordinateurs du client', [ListeOrdis(uid)]);
}

// Sur cellulaire, un lien Facebook peut s’ouvrir dans l’application.
Future<void> ouvrirLien(BuildContext context, String lien) async {
  final url = Uri.tryParse(lien);
  if (url == null) return;
  final facebook = url.host == 'facebook.com' ||
      url.host.endsWith('.facebook.com') ||
      url.host == 'fb.com';
  final mobile = defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (!facebook || !mobile) {
    await launchUrl(url, mode: LaunchMode.externalApplication);
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.facebook),
          title: const Text('Ouvrir dans l’application Facebook'),
          onTap: () {
            launchUrl(
                Uri.parse(
                    'fb://facewebmodal/f?href=${Uri.encodeComponent(lien)}'),
                webOnlyWindowName: '_self');
            Navigator.pop(c);
          },
        ),
        ListTile(
          leading: const Icon(Icons.public),
          title: const Text('Ouvrir dans le navigateur'),
          subtitle: const Text('Si l’application ne s’ouvre pas'),
          onTap: () {
            launchUrl(url, mode: LaunchMode.externalApplication);
            Navigator.pop(c);
          },
        ),
      ]),
    ),
  );
}

// À REMPLIR avant la mise en ligne publique.
const facebookRsl =
    'https://www.facebook.com/profile.php?id=61583045793534';
const territoire = 'Centre-du-Québec';
const delai = 'variable selon les techniciens disponibles';
const responsable = 'RSL Informatique';
const conservation =
    'les demandes, messages et fiches d’ordinateur sont conservés 2 ans après ta dernière activité, et les comptes inactifs depuis 2 ans sont supprimés. Les factures sont conservées 6 ans, comme l’exigent les lois fiscales';

class Joindre extends StatelessWidget {
  const Joindre({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: versionContenu,
      builder: (context, _, __) => Page('Nous joindre', [
        Text(texteSite('joindre').isNotEmpty
            ? texteSite('joindre')
            : joindreDefaut),
        const SizedBox(height: 16),
        FilledButton.tonalIcon(
          icon: const Icon(Icons.facebook),
          label: const Text('Nous écrire sur Facebook'),
          onPressed: () => ouvrirLien(context, facebookRsl),
        ),
        const SizedBox(height: 8),
        SiTech(
            child: FilledButton(
          onPressed: () => aller(context, const Contact('Question générale')),
          child: const Text('Demander de l’aide'),
        )),
      ]));
}

class Confidentialite extends StatelessWidget {
  const Confidentialite({super.key});
  @override
  Widget build(BuildContext context) => Page('Confidentialité et sécurité', [
        texteConfidentialite,
      ]);
}

const texteConfidentialite = Text('POLITIQUE DE CONFIDENTIALITÉ\n\n'
            'Responsable des renseignements personnels : $responsable, $courriel.\n\n'
            'Ce que nous recueillons : ton nom, ton courriel ou téléphone, la description du problème et les solutions consultées, seulement quand tu envoies une demande.\n\n'
            'Pourquoi : pour répondre à ta demande et planifier le service.\n\n'
            'Fiche de technicien : son prénom, sa photo, sa région, ses spécialités et sa présentation sont publics après approbation par l’admin. Son téléphone et son courriel ne sont pas affichés.\n\n'
            'Tests de vitesse : si tu es connecté, la date, les résultats, le type d’appareil et ton fournisseur internet sont ajoutés à ton compte et visibles par les techniciens. Ton adresse IP n’est pas enregistrée.\n\n'
            'Compteur de visites : ton navigateur retient la date de ta dernière visite pour compter les nouveaux visiteurs et les retours. Seuls des totaux sont enregistrés par ce compteur, sans adresse IP.\n\n'
            'Logiciel Windows : seulement si tu l’acceptes, il envoie au plus une fois par jour un numéro créé au hasard, sa version et la date, pour compter les ordinateurs qui l’utilisent. Ce numéro n’est pas lié à ton nom ni à ton compte. Tu peux refuser ou changer d’avis au bas du « Bilan de santé » du logiciel, ce qui efface ce qui avait été envoyé. Une entrée sans nouvelles depuis 12 mois est supprimée.\n\n'
            'Fournisseurs : Netlify héberge le site et reçoit le formulaire. Cloudflare et ipwho.is servent au test de vitesse et reçoivent alors ton adresse IP. Google Firebase gère les comptes (nom, courriel, rôle), les demandes, les candidatures et les messages du clavardage, les avis, les propositions de contenu, les appareils et les caractéristiques des ordinateurs envoyées par l’outil, les rendez-vous, les rapports et les factures, et compte les visites et les personnes en ligne avec un identifiant anonyme. Ces renseignements peuvent être traités hors du Québec.\n\n'
            'Conservation : $conservation.\n\n'
            'Ton historique « Mes demandes » reste dans ce navigateur et tu peux l’effacer.\n\n'
            'Invitations et crédits : si tu t’inscris avec un lien d’invitation, nous notons quel compte t’a invité. La personne qui t’a invité voit son nombre de crédits et d’invitations, et peut recevoir un bonus si tu utilises un service de technicien dans tes 30 premiers jours.\n\n'
            'Satisfaction et témoignages : ta note et tes commentaires sont lus par l’équipe. Un témoignage n’est affiché, avec le nom que tu indiques, que si tu l’acceptes. Nous comptons aussi les problèmes réglés, sans nom.\n\n'
            'Supprimer toi-même : dans « Mon compte », le bouton « Supprimer mon compte » efface ton profil, tes demandes, ton clavardage et ton dossier. Les copies de demandes reçues par courriel et les factures ne sont pas effacées par ce bouton.\n\n'
            'Tes droits : tu peux demander l’accès, la correction ou la suppression de tes renseignements à $courriel. Tu peux aussi porter plainte à la Commission d’accès à l’information du Québec.\n\n'
            'SÉCURITÉ\n\n'
            'Les guides sont des conseils généraux. Sauvegarde tes fichiers avant une réparation.\n'
            'Odeur de brûlé ou batterie gonflée : arrête, débranche seulement si c’est sans danger et appelle un technicien.\n'
            'Fumée ou feu : sors et compose le 911.\n'
            'Ne donne jamais un mot de passe ou un code de vérification.');

DatabaseReference base(String chemin) => FirebaseDatabase.instance.ref(chemin);

Future<void> compter() async {
  await noterInvitation();
  await noterCadeau();
  try {
    final auth = FirebaseAuth.instance;
    try {
      await auth.setPersistence(Persistence.LOCAL);
    } catch (_) {
      // Hors du web, la session est déjà conservée.
    }
    await auth.authStateChanges().first;
    if (auth.currentUser == null) await auth.signInAnonymously();
    unawaited(compterFrequentation()); // indépendant des autres statistiques
    base('contenu').onValue.listen((e) {
      final v = e.snapshot.value;
      contenuSite = v is Map ? v : {};
      serviceTech.value = contenuSite['serviceTech'] == true;
      versionContenu.value++;
    }, onError: (_) {});
    DatabaseReference? ici;
    StreamSubscription<DatabaseEvent>? acces;
    auth.authStateChanges().listen((u) {
      if (u != null) ici?.set(u.uid).catchError((_) {});
      acces?.cancel();
      bloque.value = false;
      if (u != null && !u.isAnonymous) {
        noterConnexion(u.uid);
        reclamerCadeau();
        reclamerInvitation();
        acces = base('users/${u.uid}/actif').onValue.listen(
            (e) => bloque.value = e.snapshot.value == false,
            onError: (_) {});
      }
    });
    base('.info/connected').onValue.listen((e) async {
      if (e.snapshot.value != true) return;
      final moi = base('presence').push();
      ici = moi;
      await moi.onDisconnect().remove();
      await moi.set(auth.currentUser?.uid);
      final u = auth.currentUser;
      if (u != null && !u.isAnonymous) await noterConnexion(u.uid);
    });
    await base('visites').set(ServerValue.increment(1));
  } catch (e) {
    debugPrint('Statistiques : $e');
    if (FirebaseAuth.instance.currentUser == null) {
      erreurCompteur.value = 'connexion impossible : $e';
    }
  }
}

// Nouveaux visiteurs et retours. Aucune adresse IP n’est gardée : le
// navigateur retient seulement la date de sa dernière visite.
Future<void> compterFrequentation() async {
  try {
    final p = await SharedPreferences.getInstance();
    final jour = DateTime.now().toIso8601String().substring(0, 10);
    final dernier = p.getString('derniereVisite');
    if (dernier == jour) return; // une seule fois par jour
    await base('frequentation/${dernier == null ? 'nouveaux' : 'retours'}')
        .set(ServerValue.increment(1))
        .timeout(const Duration(seconds: 20));
    await p.setString('derniereVisite', jour);
  } catch (e) {
    erreurCompteur.value = '$e';
  }
}

// Raison affichée sous le compteur si la visite n’a pas pu être comptée.
final erreurCompteur = ValueNotifier<String>('');

// Le compteur affiché en tout temps, à tout le monde.
class CompteurPublic extends StatelessWidget {
  const CompteurPublic({super.key});
  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: base('frequentation').onValue,
      builder: (context, snap) {
        final d = snap.data?.snapshot;
        if (d == null) return const SizedBox.shrink();
        final nouveaux = d.child('nouveaux').value ?? 0;
        final retours = d.child('retours').value ?? 0;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Text('👋 Nouveaux visiteurs : $nouveaux\n🔁 Retours : $retours',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              ValueListenableBuilder<String>(
                  valueListenable: erreurCompteur,
                  builder: (context, erreur, _) => erreur.isEmpty
                      ? const SizedBox.shrink()
                      : Text('Visite non comptée : $erreur',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11, color: Colors.redAccent))),
            ]),
          ),
        );
      },
    );
  }
}

class BandeauTech extends StatelessWidget {
  const BandeauTech({super.key});
  @override
  Widget build(BuildContext context) => SiTech(
      child: Builder(builder: contenuTech));

  Widget contenuTech(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: base('techs').onValue,
      builder: (context, snap) {
        final dispo = snap.data?.snapshot.children.isNotEmpty ?? false;
        return Card(
          color: dispo ? const Color(0xFF065F46) : const Color(0xFF1E3A8A),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              const Icon(Icons.support_agent, size: 44, color: Colors.white),
              const SizedBox(height: 8),
              const Text('Un technicien peut t’aider',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(
                  dispo
                      ? '🟢 En ligne maintenant : aide rapide possible'
                      : 'Laisse ta demande : le délai dépend des disponibilités',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () =>
                    aller(context, const Formulaire('Question générale')),
                child: const Text('Demander un technicien'),
              ),
            ]),
          ),
        );
      },
    );
  }
}

class Compteur extends StatelessWidget {
  final String titre, chemin;
  const Compteur(this.titre, this.chemin, {super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: base(chemin).onValue,
        builder: (context, snap) {
          final d = snap.data?.snapshot;
          final valeur = snap.hasError
              ? 'accès refusé'
              : d == null
                  ? '…'
                  : chemin == 'visites'
                      ? '${d.value ?? 0}'
                      : '${d.children.length}';
          return Card(
              child: ListTile(title: Text(titre), trailing: Text(valeur)));
        },
      );
}

class EspaceTech extends StatefulWidget {
  const EspaceTech({super.key});
  @override
  State<EspaceTech> createState() => _EspaceTechState();
}

class _EspaceTechState extends State<EspaceTech> {
  final email = TextEditingController();
  final passe = TextEditingController();
  String erreur = '';

  @override
  void dispose() {
    email.dispose();
    passe.dispose();
    super.dispose();
  }

  Future<void> essayer(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) setState(() => erreur = '');
    } catch (_) {
      if (mounted) setState(() => erreur = 'L’opération a échoué.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) {
      return const Page(
          'Espace technicien', [Text('Statut non configuré.')]);
    }
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        final u = FirebaseAuth.instance.currentUser;
        if (u == null || u.isAnonymous) {
          return Page('Espace technicien', [
            TextField(
                controller: email,
                decoration: const InputDecoration(labelText: 'Courriel')),
            TextField(
                controller: passe,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mot de passe')),
            Text(erreur),
            FilledButton(
              onPressed: () => essayer(() => FirebaseAuth.instance
                  .signInWithEmailAndPassword(
                      email: email.text.trim(), password: passe.text)),
              child: const Text('Se connecter'),
            ),
          ]);
        }
        final statut = base('techs/${u.uid}');
        return Page('Espace technicien', [
          SelectableText('Ton identifiant (UID) : ${u.uid}'),
          StreamBuilder(
            stream: statut.onValue,
            builder: (context, s) => SwitchListTile(
              title: const Text('Je suis disponible'),
              value: s.data?.snapshot.value == true,
              onChanged: (v) => essayer(() async {
                if (v) {
                  await statut.onDisconnect().remove();
                  await statut.set(true);
                } else {
                  await statut.remove();
                }
              }),
            ),
          ),
          Text(erreur),
          const Compteur('Visites', 'visites'),
          const Compteur('En ligne (onglets ouverts)', 'presence'),
          const Compteur('Techniciens en ligne', 'techs'),
          TextButton(
            onPressed: () => essayer(() async {
              await statut.remove();
              await FirebaseAuth.instance.signOut();
              await FirebaseAuth.instance.signInAnonymously();
            }),
            child: const Text('Se déconnecter'),
          ),
        ]);
      },
    );
  }
}

// Mettre à true pour réafficher la connexion Google.
const googleActif = false;

Future<void> sauverProfil(String uid, String nom, String email,
        [String role = 'client']) =>
    base('users/$uid')
        .set({'nom': nom, 'email': email, 'role': role, 'actif': true});

class Compte extends StatefulWidget {
  final bool creation;
  const Compte({this.creation = false, super.key});
  @override
  State<Compte> createState() => _CompteState();
}

class _CompteState extends State<Compte> {
  final nom = TextEditingController();
  final email = TextEditingController();
  final passe = TextEditingController();
  late bool inscription = widget.creation;
  bool accord = false;
  String message = '';

  @override
  void dispose() {
    nom.dispose();
    email.dispose();
    passe.dispose();
    super.dispose();
  }

  Future<void> valider() async {
    if (inscription && (nom.text.trim().isEmpty || !accord)) {
      setState(() => message = 'Entre ton nom et coche la case.');
      return;
    }
    try {
      final auth = FirebaseAuth.instance;
      final courrielSaisi = email.text.trim();
      final c = inscription
          ? await auth.createUserWithEmailAndPassword(
              email: courrielSaisi, password: passe.text)
          : await auth.signInWithEmailAndPassword(
              email: courrielSaisi, password: passe.text);
      var avis = '';
      if (inscription) {
        try {
          await auth.setLanguageCode('fr');
          await c.user!.sendEmailVerification();
          avis = 'Compte créé. Un courriel de validation a été envoyé à '
              '$courrielSaisi. Vérifie aussi les indésirables.';
        } catch (_) {
          avis = 'Compte créé, mais le courriel de validation n’est pas parti. '
              'Utilise « Renvoyer le courriel ».';
        }
        if (mounted) setState(() => message = avis);
      }
      final uid = c.user!.uid;
      if (!(await base('users/$uid').get()).exists) {
        await sauverProfil(uid, nom.text.trim(), courrielSaisi);
      }
      passe.clear();
      if (mounted) setState(() => message = avis);
    } catch (e) {
      final code = e is FirebaseException ? e.code : '$e';
      final texte = switch (code) {
        'email-already-in-use' =>
          'Ce courriel a déjà un compte. Choisis « J’ai déjà un compte ».',
        'operation-not-allowed' =>
          'La connexion par courriel n’est pas activée dans Firebase.',
        'invalid-credential' || 'wrong-password' || 'user-not-found' =>
          'Courriel ou mot de passe incorrect.',
        'weak-password' => 'Choisis un mot de passe plus long.',
        'invalid-email' => 'Ce courriel n’est pas valide.',
        'network-request-failed' => 'Pas de connexion Internet.',
        'too-many-requests' => 'Trop d’essais. Attends quelques minutes.',
        'permission-denied' =>
          'Le profil n’a pas pu être enregistré. Vérifie les règles Firebase.',
        _ => 'Échec. Code : $code',
      };
      if (mounted) setState(() => message = texte);
    }
  }

  Future<void> avecGoogle() async {
    setState(() => message = '');
    try {
      final auth = FirebaseAuth.instance;
      await auth.setLanguageCode('fr');
      final c = await auth.signInWithPopup(GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'}));
      final u = c.user!;
      // Première visite : on crée le profil client.
      if (!(await base('users/${u.uid}').get()).exists) {
        await sauverProfil(
            u.uid, u.displayName ?? '', u.email ?? '');
      }
      await noterConnexion(u.uid);
    } catch (e) {
      final code = e is FirebaseException ? e.code : '$e';
      final texte = switch (code) {
        'popup-closed-by-user' ||
        'cancelled-popup-request' =>
          'Connexion annulée.',
        'popup-blocked' =>
          'Ton navigateur a bloqué la fenêtre Google. Autorise les fenêtres pour ce site.',
        'operation-not-allowed' =>
          'La connexion Google n’est pas activée dans Firebase.',
        'unauthorized-domain' =>
          'Ce site n’est pas dans les domaines autorisés de Firebase.',
        'account-exists-with-different-credential' =>
          'Ce courriel a déjà un compte. Connecte-toi avec le mot de passe.',
        'network-request-failed' => 'Pas de connexion Internet.',
        _ => 'Échec. Code : $code',
      };
      if (mounted) setState(() => message = texte);
    }
  }

  Future<void> verifier({bool renvoyer = false}) async {
    try {
      final auth = FirebaseAuth.instance;
      if (renvoyer) {
        await auth.setLanguageCode('fr');
        await auth.currentUser!.sendEmailVerification();
      } else {
        await auth.currentUser!.reload();
        await auth.currentUser!.getIdToken(true);
      }
      if (mounted) {
        setState(() => message = renvoyer
            ? 'Courriel renvoyé.'
            : auth.currentUser!.emailVerified
                ? 'Courriel validé.'
                : 'Pas encore validé. Clique sur le lien reçu.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Impossible pour le moment. Réessaie plus tard.');
      }
    }
  }

  Future<void> oubli() async {
    try {
      await FirebaseAuth.instance
          .sendPasswordResetEmail(email: email.text.trim());
      if (mounted) {
        setState(() => message = 'Si le compte existe, un courriel est envoyé.');
      }
    } catch (_) {
      if (mounted) setState(() => message = 'Entre un courriel valide.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) {
      return const Page('Mon compte', [Text('Comptes non configurés.')]);
    }
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final u = FirebaseAuth.instance.currentUser;
        if (u == null || u.isAnonymous) {
          return Page(inscription ? 'Inscription' : 'Connexion', [
            if (googleActif) ...[
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black87),
              icon: const Text('G',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF4285F4))),
              label: const Text('Continuer avec Google'),
              onPressed: avecGoogle,
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => aller(context, const Confidentialite()),
              child: const Text(
                  'En continuant avec Google, tu acceptes la politique de confidentialité.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12)),
            ),
            const Text('— ou avec ton courriel —',
                textAlign: TextAlign.center),
            ],
            if (inscription)
              TextField(
                  controller: nom,
                  decoration: const InputDecoration(labelText: 'Nom')),
            TextField(
                controller: email,
                decoration: const InputDecoration(labelText: 'Courriel')),
            TextField(
                controller: passe,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mot de passe')),
            if (inscription)
              CheckboxListTile(
                title: const Text(
                    'J’accepte la politique de confidentialité.'),
                value: accord,
                onChanged: (v) => setState(() => accord = v ?? false),
              ),
            Text(message),
            FilledButton(
              onPressed: valider,
              child: Text(inscription ? 'Créer mon compte' : 'Se connecter'),
            ),
            TextButton(
              onPressed: () => setState(() {
                inscription = !inscription;
                message = '';
              }),
              child: Text(inscription
                  ? 'J’ai déjà un compte'
                  : 'Créer un compte'),
            ),
            if (!inscription)
              TextButton(
                  onPressed: oubli,
                  child: const Text('Mot de passe oublié ?')),
          ]);
        }
        return StreamBuilder(
          stream: base('users/${u.uid}').onValue,
          builder: (context, profil) => FutureBuilder(
            future: base('admins/${u.uid}').get(),
            builder: (context, admin) {
              final p = profil.data?.snapshot;
              final estAdmin = admin.data?.value == true;
              final actif = p?.child('actif').value != false;
              final roleTech = actif && p?.child('role').value == 'tech';
              final estTech = roleTech &&
                  FirebaseAuth.instance.currentUser?.emailVerified == true;
              return Page('Mon compte', [
                Text('${p?.child('nom').value ?? ''}\n${u.email}'),
                if (message.isNotEmpty) Card(child: ListTile(title: Text(message))),
                if (FirebaseAuth.instance.currentUser?.emailVerified != true) ...[
                  const Text('Courriel non validé.'),
                  TextButton(
                      onPressed: verifier,
                      child: const Text('J’ai cliqué sur le lien')),
                  TextButton(
                      onPressed: () => verifier(renvoyer: true),
                      child: const Text('Renvoyer le courriel')),
                ] else
                  const Text('Courriel validé ✔'),
                if (!actif) const Text('Ce compte est désactivé.'),
                if (roleTech && !estTech)
                  const Text(
                      'Valide ton courriel pour accéder aux outils de technicien.'),
                const SizedBox(height: 12),
                grille([
                  if (actif && !roleTech && !estAdmin) ...const [
                    Tuile('Mon dossier et mes demandes', Icons.account_circle,
                        page: MonDossier()),
                    Tuile('Devenir technicien', Icons.engineering,
                        page: Devenir()),
                    Tuile('Recommander à un ami', Icons.share,
                        page: Partager()),
                  ],
                  if (estAdmin)
                    const Tuile('Panneau admin', Icons.admin_panel_settings,
                        page: PanelAdmin()),
                  if (estTech) ...outilsTech,
                  if (estTech || estAdmin)
                    const Tuile('Ma disponibilité', Icons.toggle_on,
                        page: EspaceTech()),
                ]),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () async {
                    await deconnecter();
                  },
                  child: const Text('Se déconnecter'),
                ),
              ]);
            },
          ),
        );
      },
    );
  }
}

class PanelAdmin extends StatelessWidget {
  const PanelAdmin({super.key});
  @override
  Widget build(BuildContext context) => Page('Panneau admin', [
        const InterrupteurTech(),
        const SizedBox(height: 12),
        grille(const [
          Tuile('Tickets', Icons.confirmation_number, page: Tickets()),
          Tuile('Questions à répondre', Icons.help_center,
              page: QuestionsEquipe()),
          Tuile('Facturation', Icons.request_quote, page: Facturation()),
          Tuile('Courriel aux clients', Icons.forward_to_inbox,
              page: CourrielClients()),
          Tuile('Messagerie', Icons.chat, page: Conversations()),
          Tuile('Rendez-vous des clients', Icons.event,
              page: RendezVousEquipe()),
          Tuile('Ordinateurs des clients', Icons.computer,
              page: OrdisEquipe()),
          Tuile('Utilisateurs', Icons.people, page: Utilisateurs()),
          Tuile('Fiches des techniciens', Icons.badge, page: FichesAdmin()),
          Tuile('Ma fiche et mes compétences', Icons.account_box, page: MaFiche()),
          Tuile('Satisfaction', Icons.star, page: RetoursClients()),
          Tuile('Gérer le contenu', Icons.edit_note, page: GererContenu()),
          Tuile('Crédits', Icons.toll, page: GererCredits()),
          Tuile('Inviter quelqu’un', Icons.person_add_alt_1,
              page: InviterEquipe(admin: true)),
          Tuile('Candidatures de technicien', Icons.engineering,
              page: Candidatures()),
          Tuile('Gérer les logiciels', Icons.download,
              page: GererLogiciels()),
          Tuile('Utilisation du logiciel', Icons.insights,
              page: UsageLogiciel()),
          Tuile('Commanditaires', Icons.handshake,
              page: GererCommanditaires()),
          Tuile('Propositions de commandite', Icons.mark_email_unread,
              page: PropositionsCommandite()),
          Tuile('Bannière « À savoir »', Icons.campaign,
              page: AnnonceAdmin()),
          Tuile('Infos du jour', Icons.update, page: InfosAdmin()),
          Tuile('Fiches « Apprendre »', Icons.tips_and_updates,
              page: Conseils()),
        ]),
      ]);
}

// Ordinateurs qui ont accepté d'envoyer la statistique anonyme du logiciel.
class UsageLogiciel extends StatefulWidget {
  const UsageLogiciel({super.key});
  @override
  State<UsageLogiciel> createState() => _UsageLogicielState();
}

class _UsageLogicielState extends State<UsageLogiciel> {
  @override
  void initState() {
    super.initState();
    effacerAnciennes();
  }

  Future<void> effacerAnciennes() async {
    try {
      final tout = await base('usageLogiciel').get();
      final limite = DateTime.now()
          .subtract(const Duration(days: 365))
          .millisecondsSinceEpoch;
      for (final d in tout.children) {
        final vu = d.child('vu').value;
        if (vu is num && vu < limite) await d.ref.remove();
      }
    } catch (_) {
      // Le message d'accès est affiché par la liste.
    }
  }

  @override
  Widget build(BuildContext context) => Page('Utilisation du logiciel', [
        StreamBuilder(
          stream: base('usageLogiciel').onValue,
          builder: (context, snap) {
            if (snap.hasError) {
              return const Text(
                  'Accès refusé. Publie les nouvelles règles Firebase.');
            }
            if (!snap.hasData) return const LinearProgressIndicator();
            final maintenant = DateTime.now().millisecondsSinceEpoch;
            var jour = 0, semaine = 0, mois = 0, total = 0;
            final versions = <int, int>{};
            for (final d in snap.data!.snapshot.children) {
              final vu = d.child('vu').value;
              final version = d.child('version').value;
              if (vu is! num || version is! num) continue;
              total++;
              final jours = (maintenant - vu) / 86400000;
              if (jours <= 1) jour++;
              if (jours <= 7) semaine++;
              if (jours <= 30) {
                mois++;
                versions[version.toInt()] =
                    (versions[version.toInt()] ?? 0) + 1;
              }
            }
            final numeros = versions.keys.toList()
              ..sort((a, b) => b.compareTo(a));
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (nom, nombre) in [
                    ('Dernières 24 heures', jour),
                    ('7 derniers jours', semaine),
                    ('30 derniers jours', mois),
                    ('Depuis 12 mois', total),
                  ])
                    Card(
                        child: ListTile(
                            title: Text(nom),
                            trailing: Text('$nombre',
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700)))),
                  const SizedBox(height: 12),
                  const Text('Versions (30 derniers jours)',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  if (numeros.isEmpty) const Text('Aucune pour le moment.'),
                  for (final v in numeros)
                    Text(
                        'Beta-Build-${v.toString().padLeft(3, '0')} : ${versions[v]}'),
                  const SizedBox(height: 12),
                  const Text(
                      'Seuls les ordinateurs qui ont accepté sont comptés. Une réinstallation peut compter deux fois.'),
                ]);
          },
        ),
      ]);
}

class Utilisateurs extends StatelessWidget {
  const Utilisateurs({super.key});

  String quand(Object? v) {
    if (v is! int) return 'jamais enregistrée';
    final d = DateTime.fromMillisecondsSinceEpoch(v);
    String n(int x) => x.toString().padLeft(2, '0');
    return '${d.year}-${n(d.month)}-${n(d.day)} à ${d.hour} h ${n(d.minute)}';
  }

  Future<void> changer(
      BuildContext context, DataSnapshot d, Map<String, Object?> v) async {
    try {
      await d.ref.update(v);
      if (v['actif'] == false || v['role'] == 'client') {
        await base('techs/${d.key}').remove();
        await base('fichesTechs/${d.key}').remove();
        await base('fichesEnAttente/${d.key}').remove();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('La modification a échoué : $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Page('Utilisateurs', [
        FilledButton.icon(
          icon: const Icon(Icons.person_add),
          label: const Text('Ajouter un utilisateur'),
          onPressed: () => showDialog(
              context: context, builder: (_) => const Fiche()),
        ),
        StreamBuilder(
          stream: base('presence').onValue,
          builder: (context, presence) => StreamBuilder(
            stream: base('users').onValue,
            builder: (context, snap) {
              if (snap.hasError) return const Text('Accès refusé.');
              if (!snap.hasData) return const LinearProgressIndicator();
              final enLigne = {
                for (final x in presence.data?.snapshot.children ??
                    const <DataSnapshot>[])
                  x.value
              };
              return Column(children: [
                for (final d in snap.data!.snapshot.children)
                  Card(
                    key: ValueKey(d.key),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(children: [
                        ListTile(
                          leading: Icon(Icons.circle,
                              color: enLigne.contains(d.key)
                                  ? Colors.green
                                  : Colors.grey),
                          title: Text('${d.child('nom').value}'),
                          subtitle: Text('${d.child('email').value}\n'
                              '${d.child('telephone').value ?? 'Aucun téléphone'}\n'
                              '${enLigne.contains(d.key) ? 'En ligne' : 'Hors ligne'}\n'
                              'Dernière connexion : ${quand(d.child('derniere').value)}'),
                          trailing: IconButton(
                            tooltip: 'Modifier le nom',
                            icon: const Icon(Icons.edit),
                            onPressed: () => showDialog(
                                context: context, builder: (_) => Fiche(d)),
                          ),
                        ),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.toll, size: 20),
                              const SizedBox(width: 6),
                              SoldeCredits(d.key!),
                              const SizedBox(width: 12),
                              Flexible(
                                child: FilledButton.tonal(
                                  onPressed: () => ajusterCredits(context,
                                      d.key!, '${d.child('nom').value}', 1),
                                  child: const Text('Ajouter des crédits'),
                                ),
                              ),
                            ]),
                        TextButton.icon(
                          icon: const Icon(Icons.mail),
                          label: const Text('Dossier et messages'),
                          onPressed: () =>
                              aller(context, DossierClient(d.key!)),
                        ),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                                value: 'client', label: Text('Client')),
                            ButtonSegment(
                                value: 'tech', label: Text('Technicien')),
                          ],
                          selected: {
                            d.child('role').value == 'tech' ? 'tech' : 'client'
                          },
                          onSelectionChanged: (v) =>
                              changer(context, d, {'role': v.first}),
                        ),
                        InterrupteurCoAdmin(d.key!),
                        SwitchListTile(
                          title: const Text('Bloquer l’accès'),
                          value: d.child('actif').value == false,
                          // Impossible de se bloquer soi-même.
                          onChanged: d.key == monUid()
                              ? null
                              : (v) => changer(context, d, {'actif': !v}),
                        ),
                      ]),
                    ),
                  ),
              ]);
            },
          ),
        ),
      ]);
}

class Fiche extends StatefulWidget {
  final DataSnapshot? d;
  const Fiche([this.d, Key? key]) : super(key: key);
  @override
  State<Fiche> createState() => _FicheState();
}

class _FicheState extends State<Fiche> {
  late final nom =
      TextEditingController(text: '${widget.d?.child('nom').value ?? ''}');
  final email = TextEditingController();
  final passe = TextEditingController();
  late bool tech = widget.d?.child('role').value == 'tech';
  late bool actif = widget.d?.child('actif').value != false;
  bool enCours = false;
  String erreur = '';

  @override
  void dispose() {
    nom.dispose();
    email.dispose();
    passe.dispose();
    super.dispose();
  }

  Future<void> sauver() async {
    setState(() => enCours = true);
    final role = tech ? 'tech' : 'client';
    try {
      final d = widget.d;
      if (d == null) {
        // Application secondaire : l’admin reste connecté.
        final autre = await Firebase.initializeApp(
            name: 'creation', options: Firebase.app().options);
        try {
          final auth = FirebaseAuth.instanceFor(app: autre);
          final c = await auth.createUserWithEmailAndPassword(
              email: email.text.trim(), password: passe.text);
          await sauverProfil(
              c.user!.uid, nom.text.trim(), email.text.trim(), role);
          await c.user!.sendEmailVerification();
          await auth.signOut();
        } finally {
          await autre.delete();
        }
      } else {
        await base('users/${d.key}')
            .update({'nom': nom.text.trim(), 'role': role, 'actif': actif});
        if (!tech || !actif) await base('techs/${d.key}').remove();
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      final code = e is FirebaseException ? e.code : '$e';
      if (mounted) {
        setState(() {
          enCours = false;
          erreur = code == 'email-already-in-use'
              ? 'Ce courriel est déjà utilisé.'
              : 'L’enregistrement a échoué. Code : $code';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.d == null ? 'Nouvel utilisateur' : 'Modifier'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: nom,
                decoration: const InputDecoration(labelText: 'Nom')),
            if (widget.d == null) ...[
              TextField(
                  controller: email,
                  decoration: const InputDecoration(labelText: 'Courriel')),
              TextField(
                  controller: passe,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Mot de passe temporaire')),
            ],
            SwitchListTile(
                title: const Text('Technicien'),
                value: tech,
                onChanged: (v) => setState(() => tech = v)),
            if (widget.d != null)
              SwitchListTile(
                  title: const Text('Compte actif'),
                  value: actif,
                  onChanged: (v) => setState(() => actif = v)),
            Text(erreur),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: enCours ? null : sauver,
              child: const Text('Enregistrer')),
        ],
      );
}

Widget option(BuildContext c, IconData i, String titre, Widget page) =>
    Option(i, titre, page);

// Un choix de menu. Dans une page, les choix qui se suivent sont affichés
// en tuiles ; ailleurs (résultats de recherche), en liste.
class Option extends StatelessWidget {
  final IconData icone;
  final String titre;
  final Widget page;
  const Option(this.icone, this.titre, this.page, {super.key});

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icone),
          title: Text(titre),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (nouveautes.contains(titre)) const Nouveau(),
            const Icon(Icons.chevron_right),
          ]),
          onTap: () => aller(context, page),
        ),
      );
}

// Regroupe les choix de menu qui se suivent dans une grille de tuiles.
List<Widget> enTuiles(List<Widget> enfants) {
  final resultat = <Widget>[];
  var groupe = <Widget>[];
  var rang = 0;
  void fermer() {
    if (groupe.isEmpty) return;
    resultat.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: grille(groupe)));
    groupe = [];
  }

  for (final e in enfants) {
    if (e is Option) {
      groupe.add(Tuile(e.titre, e.icone, page: e.page, rang: rang++));
    } else {
      fermer();
      resultat.add(e);
    }
  }
  fermer();
  return resultat;
}

String? monUid() {
  if (!firebaseOk) return null;
  final u = FirebaseAuth.instance.currentUser;
  return u == null || u.isAnonymous ? null : u.uid;
}

// Numéro du ticket de la dernière demande envoyée.
String dernierTicket = '';

Future<bool> sauverDemande(String service, String description,
    Map<String, String> infos) async {
  if (!firebaseOk) return false;
  try {
    final auth = FirebaseAuth.instance;
    // Un visiteur sans compte reçoit un identifiant anonyme.
    final uid = auth.currentUser?.uid ??
        (await auth.signInAnonymously()).user!.uid;
    final d = DateTime.now();
    final ticket = base('demandes/$uid').push();
    await ticket
        .set({
          'service': service,
          'description': description,
          'date': '${d.day}/${d.month}/${d.year}',
          'statut': 'Reçue',
          ...infos,
        })
        .timeout(const Duration(seconds: 15));
    dernierTicket = numeroTicket(ticket.key!);
    // Sans attendre : la demande est déjà enregistrée.
    envoyerConfirmation(ticket.key!);
    return true;
  } catch (e) {
    debugPrint('Demande : $e');
    return false;
  }
}

class Statut extends StatelessWidget {
  const Statut({super.key});
  @override
  Widget build(BuildContext context) => Page('Statut de ma demande', [
        if (monUid() != null)
          SiTech(
              child: FilledButton.icon(
                  icon: const Icon(Icons.chat),
                  label: const Text('Parler avec un technicien'),
                  onPressed: () => aller(context, Clavardage(monUid()!)))),
        StreamBuilder(
          stream: base('demandes/${monUid()}').onValue,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Lecture impossible.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste = snap.data!.snapshot.children.toList().reversed;
            if (liste.isEmpty) {
              return const Text('Aucune demande envoyée avec ce compte.');
            }
            return Column(children: [
              for (final d in liste)
                Card(
                  child: ListTile(
                    title: Text(
                        '${numeroTicket(d.key!)} · ${d.child('service').value} : ${d.child('statut').value}'),
                    subtitle: Text(
                        '${d.child('date').value}\n${d.child('description').value}'),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

const statutsTicket = ['Reçue', 'En cours', 'En attente', 'Terminée'];
const prioritesTicket = ['Basse', 'Normale', 'Urgente'];

// Numéro lisible tiré de l’identifiant de la demande.
String numeroTicket(String cle) {
  final c = cle
      .replaceAll(RegExp('[^A-Za-z0-9]'), '')
      .toUpperCase()
      .padLeft(6, '0');
  return 'RT-${c.substring(c.length - 6)}';
}

String dureeTexte(int minutes) => minutes < 60
    ? '$minutes min'
    : '${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')}';

Color couleurPriorite(String p) => switch (p) {
      'Urgente' => Colors.redAccent,
      'Basse' => Colors.blueGrey,
      _ => Colors.amber,
    };

List<DataSnapshot> journalTicket(DataSnapshot? t) =>
    t?.child('journal').children.toList() ?? [];

int minutesTicket(DataSnapshot? t) => journalTicket(t).fold(
    0,
    (total, e) =>
        total + ((e.child('minutes').value as num?)?.toInt() ?? 0));

// Rapport en texte. La version client n’a pas les notes internes.
String rapportTicket(String cle, DataSnapshot d, DataSnapshot? t,
    {required bool pourClient}) {
  String v(String c) => valeur(d, c);
  final priorite = '${t?.child('priorite').value ?? 'Normale'}';
  final lignes = <String>[
    'RAPPORT D’INTERVENTION — RépareToi',
    'Ticket : ${numeroTicket(cle)}',
    'Ouvert le : ${v('date')}',
    'État : ${v('statut')}',
    if (!pourClient) 'Priorité : $priorite',
    '',
    'Client : ${v('nom')}',
    'Contact : ${v('contact')}',
    'Service : ${v('service')}',
    if (v('type').isNotEmpty) 'Intervention : ${v('type')}',
    if (v('techNom').isNotEmpty) 'Technicien : ${v('techNom')}',
    '',
    'PROBLÈME',
    v('description'),
    '',
    'TRAVAIL EFFECTUÉ',
  ];
  var total = 0;
  for (final e in journalTicket(t)) {
    final interne = e.child('interne').value == true;
    final minutes = (e.child('minutes').value as num?)?.toInt() ?? 0;
    total += minutes;
    if (pourClient && interne) continue;
    lignes.add('- ${valeur(e, 'jour')} (${valeur(e, 'auteur')}'
        '${minutes > 0 ? ', ${dureeTexte(minutes)}' : ''})'
        '${interne ? ' [note interne]' : ''} : ${valeur(e, 'texte')}');
  }
  lignes.addAll([
    '',
    'Temps total : ${dureeTexte(total)}',
    '',
    'SOLUTION',
    v('solution').isEmpty ? 'À venir' : v('solution'),
  ]);
  return lignes.join('\n');
}

// Copie du rapport complet par courriel, avec les formulaires Netlify.
Future<bool> sauvegarderRapport(String uid, String cle) async {
  try {
    final d = await base('demandes/$uid/$cle').get();
    final t = await base('tickets/$uid/$cle').get();
    final r = await http.post(Uri.base.resolve('/__forms.html'), body: {
      'form-name': 'rapport',
      'ticket': numeroTicket(cle),
      'technicien': valeur(d, 'techNom'),
      'client': valeur(d, 'nom'),
      'rapport': rapportTicket(cle, d, t, pourClient: false),
    }).timeout(const Duration(seconds: 20));
    return r.statusCode == 200;
  } catch (e) {
    debugPrint('Rapport : $e');
    return false;
  }
}

class Tickets extends StatefulWidget {
  const Tickets({super.key});
  @override
  State<Tickets> createState() => _TicketsState();
}

class _TicketsState extends State<Tickets> {
  String filtre = 'Ouverts';
  String recherche = '';

  @override
  Widget build(BuildContext context) => Page('Tickets', [
        TextField(
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Numéro, client, service ou mot'),
            onChanged: (v) =>
                setState(() => recherche = v.trim().toLowerCase())),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in ['Ouverts', ...statutsTicket, 'Tous'])
            ChoiceChip(
                label: Text(f),
                selected: filtre == f,
                onSelected: (_) => setState(() => filtre = f)),
        ]),
        const SizedBox(height: 8),
        StreamBuilder(
          stream: base('demandes').onValue,
          builder: (context, demandes) => StreamBuilder(
            stream: base('tickets').onValue,
            builder: (context, infos) {
              if (demandes.hasError) return const Text('Accès refusé.');
              if (!demandes.hasData) return const LinearProgressIndicator();
              String priorite(String uid, String id) =>
                  '${infos.data?.snapshot.child('$uid/$id/priorite').value ?? 'Normale'}';
              final liste = <(String, DataSnapshot)>[];
              for (final client in demandes.data!.snapshot.children) {
                for (final d in client.children) {
                  final statut = valeur(d, 'statut');
                  if (filtre == 'Ouverts' && statut == 'Terminée') continue;
                  if (filtre != 'Ouverts' &&
                      filtre != 'Tous' &&
                      statut != filtre) {
                    continue;
                  }
                  final texte = '${numeroTicket(d.key!)} ${valeur(d, 'nom')} '
                          '${valeur(d, 'service')} ${valeur(d, 'description')} '
                          '${valeur(d, 'techNom')}'
                      .toLowerCase();
                  if (!texte.contains(recherche)) continue;
                  liste.add((client.key!, d));
                }
              }
              // Urgents d’abord, puis les plus récents.
              int rang((String, DataSnapshot) x) =>
                  prioritesTicket.indexOf(priorite(x.$1, x.$2.key!));
              liste.sort((a, b) {
                final r = rang(b).compareTo(rang(a));
                return r != 0 ? r : b.$2.key!.compareTo(a.$2.key!);
              });
              if (liste.isEmpty) return const Text('Aucun ticket ici.');
              return Column(children: [
                for (final (uid, d) in liste)
                  Card(
                    child: ListTile(
                      leading: Icon(Icons.confirmation_number,
                          color: couleurPriorite(priorite(uid, d.key!))),
                      title: Text(
                          '${numeroTicket(d.key!)} · ${valeur(d, 'service')}'),
                      subtitle: Text(
                          '${valeur(d, 'nom')} · ${valeur(d, 'date')}\n'
                          '${valeur(d, 'statut')} · ${priorite(uid, d.key!)}'
                          '${valeur(d, 'techNom').isEmpty ? '' : ' · ${valeur(d, 'techNom')}'}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => aller(context, FicheTicket(uid, d.key!)),
                    ),
                  ),
              ]);
            },
          ),
        ),
      ]);
}

class FicheTicket extends StatefulWidget {
  final String uid, cle;
  const FicheTicket(this.uid, this.cle, {super.key});
  @override
  State<FicheTicket> createState() => _FicheTicketState();
}

class _FicheTicketState extends State<FicheTicket> {
  final travail = TextEditingController();
  final minutes = TextEditingController();
  final solution = TextEditingController();
  bool interne = false, solutionLue = false, enCours = false;
  String message = '';

  String get uid => widget.uid;
  String get cle => widget.cle;

  @override
  void dispose() {
    travail.dispose();
    minutes.dispose();
    solution.dispose();
    super.dispose();
  }

  Future<void> ajouterNote() async {
    if (travail.text.trim().isEmpty || enCours) return;
    setState(() => enCours = true);
    await tenter(context, () async {
      final qui = await signature();
      final d = DateTime.now();
      String n(int x) => x.toString().padLeft(2, '0');
      await base('tickets/$uid/$cle/journal').push().set({
        'date': ServerValue.timestamp,
        'jour': '${d.year}-${n(d.month)}-${n(d.day)} ${n(d.hour)}:${n(d.minute)}',
        'texte': travail.text.trim(),
        'minutes': (int.tryParse(minutes.text.trim()) ?? 0).clamp(0, 1440),
        'auteur': qui['techNom'] ?? 'Équipe',
        'auteurUid': qui['tech'],
        'interne': interne,
      });
      travail.clear();
      minutes.clear();
    });
    if (mounted) setState(() => enCours = false);
  }

  Future<void> changerStatut(String v, String service) async {
    if (v == 'Terminée' && solution.text.trim().isEmpty) {
      setState(() => message = 'Écris la solution avant de fermer le ticket.');
      return;
    }
    await tenter(context, () async {
      await base('demandes/$uid/$cle').update({
        'statut': v,
        if (v == 'En cours') 'dateEnCours': ServerValue.timestamp,
        if (v == 'En cours') ...await signature(),
        if (v == 'Terminée') 'dateFin': ServerValue.timestamp,
        if (v == 'Terminée') 'solution': solution.text.trim(),
        if (v == 'Terminée') ...await signature(),
      });
    });
    if (v != 'Terminée') return;
    final ok = await sauvegarderRapport(uid, cle);
    if (!mounted) return;
    setState(() => message = ok
        ? 'Ticket fermé. Sauvegarde du rapport envoyée ✔'
        : 'Ticket fermé, mais la sauvegarde n’est pas partie.');
    if (service != serviceAchat) await proposerBonus(context, uid);
  }

  Future<void> ecrireAuClientParCourriel(DataSnapshot d, DataSnapshot? t) async {
    var adresse = RegExp(r'[^\s:]+@[^\s]+')
            .firstMatch(valeur(d, 'contact'))
            ?.group(0) ??
        '';
    if (adresse.isEmpty) {
      try {
        adresse = '${(await base('users/$uid/email').get()).value ?? ''}';
      } catch (_) {}
    }
    final rapport = rapportTicket(cle, d, t, pourClient: true);
    // Le texte est aussi copié : un long rapport peut être coupé par le courriel.
    await Clipboard.setData(ClipboardData(text: rapport));
    await launchUrl(Uri.parse('mailto:$adresse'
        '?subject=${Uri.encodeComponent('Rapport ${numeroTicket(cle)} — RépareToi')}'
        '&body=${Uri.encodeComponent(rapport.length > 1500 ? 'Colle ici le rapport copié (Ctrl + V).' : rapport)}'));
    if (mounted) {
      setState(() => message = 'Rapport copié. Vérifie le courriel avant de l’envoyer.');
    }
  }

  @override
  Widget build(BuildContext context) => Page(numeroTicket(cle), [
        StreamBuilder(
          stream: base('demandes/$uid/$cle').onValue,
          builder: (context, demande) => StreamBuilder(
            stream: base('tickets/$uid/$cle').onValue,
            builder: (context, infos) {
              if (demande.hasError) return const Text('Accès refusé.');
              final d = demande.data?.snapshot;
              if (d == null) return const LinearProgressIndicator();
              if (!d.exists) return const Text('Ce ticket n’existe plus.');
              final t = infos.data?.snapshot;
              if (!solutionLue) {
                solutionLue = true;
                solution.text = valeur(d, 'solution');
              }
              final statut = valeur(d, 'statut');
              final priorite = '${t?.child('priorite').value ?? 'Normale'}';
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: ListTile(
                        title: Text(
                            '${valeur(d, 'service')} · ${valeur(d, 'nom')}'),
                        subtitle: SelectableText(
                            '${valeur(d, 'date')} · ${valeur(d, 'type')}\n'
                            '${valeur(d, 'contact')}\n'
                            '${valeur(d, 'techDemandeNom').isEmpty ? '' : 'Technicien demandé : ${valeur(d, 'techDemandeNom')}\n'}'
                            '\n${valeur(d, 'description')}'),
                        trailing: IconButton(
                            tooltip: 'Message au client',
                            icon: const Icon(Icons.chat),
                            onPressed: () => ecrireAuClient(context, uid)),
                      ),
                    ),
                    DernierTest(uid),
                    const Text('État'),
                    Wrap(spacing: 8, children: [
                      for (final v in statutsTicket)
                        ChoiceChip(
                            label: Text(v),
                            selected: statut == v,
                            onSelected: (_) {
                              if (statut != v) {
                                changerStatut(v, valeur(d, 'service'));
                              }
                            }),
                    ]),
                    const SizedBox(height: 8),
                    const Text('Priorité'),
                    Wrap(spacing: 8, children: [
                      for (final v in prioritesTicket)
                        ChoiceChip(
                            label: Text(v),
                            selected: priorite == v,
                            onSelected: (_) => tenter(
                                context,
                                () => base('tickets/$uid/$cle/priorite')
                                    .set(v))),
                    ]),
                    const Divider(height: 32),
                    Text(
                        'Journal de travail · ${dureeTexte(minutesTicket(t))}',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    for (final e in journalTicket(t))
                      ListTile(
                        leading: Icon(e.child('interne').value == true
                            ? Icons.lock
                            : Icons.build),
                        title: Text(valeur(e, 'texte')),
                        subtitle: Text(
                            '${valeur(e, 'jour')} · ${valeur(e, 'auteur')} · '
                            '${dureeTexte((e.child('minutes').value as num?)?.toInt() ?? 0)}'),
                      ),
                    TextField(
                        controller: travail,
                        maxLength: 1500,
                        maxLines: 3,
                        decoration: const InputDecoration(
                            labelText: 'Ce que tu as fait (sans mot de passe)')),
                    TextField(
                        controller: minutes,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Temps passé (minutes)')),
                    CheckboxListTile(
                        value: interne,
                        title: const Text(
                            'Note interne (absente du rapport client)'),
                        onChanged: (v) =>
                            setState(() => interne = v ?? false)),
                    FilledButton.tonal(
                        onPressed: enCours ? null : ajouterNote,
                        child: const Text('Ajouter au journal')),
                    const Divider(height: 32),
                    TextField(
                        controller: solution,
                        maxLength: 1500,
                        maxLines: 3,
                        decoration: const InputDecoration(
                            labelText:
                                'Solution (visible par le client, requise pour fermer)')),
                    if (message.isNotEmpty)
                      Text(message, textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    FutureBuilder(
                        future: estAdmin(),
                        builder: (context, admin) {
                          if (admin.data != true) {
                            return const SizedBox.shrink();
                          }
                          final numero = '${t?.child('facture').value ?? ''}';
                          if (numero.isNotEmpty) {
                            return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text('Facturé : $numero',
                                    textAlign: TextAlign.center));
                          }
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: FilledButton.icon(
                                icon: const Icon(Icons.request_quote),
                                label: const Text('Facturer ce ticket'),
                                onPressed: () => aller(context,
                                    EditeurFacture(uid, ticket: cle))),
                          );
                        }),
                    FilledButton.icon(
                        icon: const Icon(Icons.save),
                        label: const Text('Envoyer la sauvegarde'),
                        onPressed: () async {
                          final ok = await sauvegarderRapport(uid, cle);
                          if (mounted) {
                            setState(() => message = ok
                                ? 'Sauvegarde envoyée ✔'
                                : 'L’envoi a échoué (fonctionne sur le site Netlify).');
                          }
                        }),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                        icon: const Icon(Icons.mail),
                        label: const Text('Envoyer le rapport au client'),
                        onPressed: () => ecrireAuClientParCourriel(d, t)),
                    TextButton.icon(
                        icon: const Icon(Icons.copy),
                        label: const Text('Copier le rapport complet'),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(
                              text: rapportTicket(cle, d, t,
                                  pourClient: false)));
                          if (mounted) {
                            setState(() => message = 'Rapport copié ✔');
                          }
                        }),
                  ]);
            },
          ),
        ),
      ]);
}

Future<bool> estAdmin() async {
  final uid = monUid();
  if (uid == null) return false;
  try {
    return (await base('admins/$uid').get()).value == true;
  } catch (_) {
    return false;
  }
}

// Montants gardés en cents pour éviter les erreurs d’arrondi.
int? enCents(String texte) {
  final v = double.tryParse(
      texte.replaceAll('\$', '').replaceAll(' ', '').replaceAll(',', '.'));
  if (v == null || !v.isFinite || v < 0 || v > 1000000) return null;
  return (v * 100).round();
}

String argent(int cents) =>
    '${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')} \$';

class Facturation extends StatelessWidget {
  const Facturation({super.key});

  Future<void> changer(
      BuildContext context, DataSnapshot f, String statut) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${valeur(f, 'numero')} : marquer « $statut » ?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirmer')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await tenter(context, () async {
      final copie =
          'dossier/${valeur(f, 'client')}/documents/${f.key}';
      final existe = (await base(copie).get()).exists;
      await FirebaseDatabase.instance.ref().update({
        'factures/${f.key}/statut': statut,
        if (existe) '$copie/statut': statut,
      });
    });
  }

  Future<void> lienPaiement(BuildContext context, DataSnapshot f) async {
    final champ = TextEditingController(text: valeur(f, 'lien'));
    final v = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Lien de paiement de ${valeur(f, 'numero')}'),
        content: TextField(
            controller: champ,
            decoration: const InputDecoration(
                labelText: 'Lien https:// (vide pour l’enlever)')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, champ.text.trim()),
              child: const Text('Enregistrer')),
        ],
      ),
    );
    if (v == null || !context.mounted) return;
    if (v.isNotEmpty && !v.startsWith('https://')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Le lien doit commencer par https://')));
      return;
    }
    await tenter(context, () async {
      final copie = 'dossier/${valeur(f, 'client')}/documents/${f.key}';
      final existe = (await base(copie).get()).exists;
      await FirebaseDatabase.instance.ref().update({
        'factures/${f.key}/lien': v.isEmpty ? null : v,
        if (existe) '$copie/lien': v.isEmpty ? null : v,
      });
    });
  }

  @override
  Widget build(BuildContext context) => Page('Facturation', [
        option(context, Icons.settings, 'Réglages de facturation',
            const ReglagesFacturation()),
        StreamBuilder(
          stream: base('factures').onValue,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste =
                snap.data!.snapshot.children.toList().reversed.toList();
            int total(String statut) => liste
                .where((f) => valeur(f, 'statut') == statut)
                .fold(
                    0,
                    (s, f) =>
                        s + ((f.child('total').value as num?)?.toInt() ?? 0));
            return Column(children: [
              Card(
                child: ListTile(
                  title: Text('À recevoir : ${argent(total('À payer'))}'),
                  subtitle: Text('Payé : ${argent(total('Payée'))}'),
                ),
              ),
              if (liste.isEmpty)
                const Text(
                    'Aucune facture. Ouvre un ticket pour le facturer.'),
              for (final f in liste)
                Card(
                  child: ExpansionTile(
                    title: Text(
                        '${valeur(f, 'numero')} · ${valeur(f, 'nom')}'),
                    subtitle: Text(
                        '${valeur(f, 'date')} · ${argent((f.child('total').value as num?)?.toInt() ?? 0)} · ${valeur(f, 'statut')}'),
                    childrenPadding: const EdgeInsets.all(12),
                    children: [
                      SelectableText(valeur(f, 'texte')),
                      Wrap(spacing: 8, children: [
                        if (valeur(f, 'statut') == 'À payer') ...[
                          FilledButton(
                              onPressed: () => changer(context, f, 'Payée'),
                              child: const Text('Payée')),
                          OutlinedButton.icon(
                              icon: const Icon(Icons.link),
                              label: Text(valeur(f, 'lien').isEmpty
                                  ? 'Ajouter un lien de paiement'
                                  : 'Changer le lien de paiement'),
                              onPressed: () => lienPaiement(context, f)),
                          OutlinedButton(
                              onPressed: () => changer(context, f, 'Annulée'),
                              child: const Text('Annuler la facture')),
                        ],
                        TextButton.icon(
                            icon: const Icon(Icons.copy),
                            label: const Text('Copier'),
                            onPressed: () => Clipboard.setData(
                                ClipboardData(text: valeur(f, 'texte')))),
                      ]),
                    ],
                  ),
                ),
            ]);
          },
        ),
      ]);
}

class ReglagesFacturation extends StatefulWidget {
  const ReglagesFacturation({super.key});
  @override
  State<ReglagesFacturation> createState() => _ReglagesFacturationState();
}

class _ReglagesFacturationState extends State<ReglagesFacturation> {
  static const champs = [
    ('entreprise', 'Nom de l’entreprise'),
    ('adresse', 'Adresse et téléphone'),
    ('taux', 'Taux horaire (\$)'),
    ('tps', 'Numéro de TPS (vide si non inscrit)'),
    ('tvq', 'Numéro de TVQ (vide si non inscrit)'),
    ('paiement', 'Comment payer'),
  ];
  final saisies = {for (final c in champs) c.$1: TextEditingController()};
  String message = '';

  @override
  void initState() {
    super.initState();
    lire();
  }

  Future<void> lire() async {
    try {
      final r = await base('facturation').get();
      for (final c in champs) {
        saisies[c.$1]!.text = valeur(r, c.$1);
      }
    } catch (e) {
      if (mounted) setState(() => message = 'Réglages non lus : $e');
    }
  }

  @override
  void dispose() {
    for (final c in saisies.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Page('Réglages de facturation', [
        for (final c in champs)
          TextField(
              controller: saisies[c.$1],
              maxLength: 200,
              decoration: InputDecoration(labelText: c.$2)),
        if (message.isNotEmpty) Text(message, textAlign: TextAlign.center),
        FilledButton(
            onPressed: () => tenter(context, () async {
                  await base('facturation').set({
                    for (final c in champs) c.$1: saisies[c.$1]!.text.trim()
                  });
                  if (mounted) setState(() => message = 'Enregistré ✔');
                }),
            child: const Text('Enregistrer')),
      ]);
}

class EditeurFacture extends StatefulWidget {
  final String uid;
  final String? ticket;
  const EditeurFacture(this.uid, {this.ticket, super.key});
  @override
  State<EditeurFacture> createState() => _EditeurFactureState();
}

class _EditeurFactureState extends State<EditeurFacture> {
  final nom = TextEditingController();
  final detail = TextEditingController();
  final montant = TextEditingController();
  DataSnapshot? reglages;
  bool enCours = false, pret = false;
  String message = '';

  @override
  void initState() {
    super.initState();
    preparer();
  }

  @override
  void dispose() {
    nom.dispose();
    detail.dispose();
    montant.dispose();
    super.dispose();
  }

  Future<void> preparer() async {
    try {
      reglages = await base('facturation').get();
      nom.text =
          '${(await base('users/${widget.uid}/nom').get()).value ?? ''}';
      final cle = widget.ticket;
      if (cle != null) {
        final d = await base('demandes/${widget.uid}/$cle').get();
        final t = await base('tickets/${widget.uid}/$cle').get();
        if (valeur(d, 'nom').isNotEmpty) nom.text = valeur(d, 'nom');
        final minutes = minutesTicket(t);
        final taux = enCents(valeur(reglages!, 'taux')) ?? 0;
        detail.text = 'Ticket ${numeroTicket(cle)} : ${valeur(d, 'service')}\n'
            '${valeur(d, 'solution')}\n'
            'Temps : ${dureeTexte(minutes)} à ${argent(taux)} / h';
        montant.text = ((minutes * taux / 60).round() / 100).toStringAsFixed(2);
      }
      pret = true;
    } catch (e) {
      message = 'Lecture impossible : $e';
    }
    if (mounted) setState(() {});
  }

  bool get taxable =>
      reglages != null &&
      valeur(reglages!, 'tps').isNotEmpty &&
      valeur(reglages!, 'tvq').isNotEmpty;

  Future<void> emettre() async {
    final base_ = enCents(montant.text);
    if (nom.text.trim().isEmpty ||
        detail.text.trim().isEmpty ||
        base_ == null ||
        base_ == 0) {
      setState(() =>
          message = 'Écris le nom, le détail et un montant plus grand que 0.');
      return;
    }
    setState(() => enCours = true);
    try {
      final cle = widget.ticket;
      if (cle != null &&
          (await base('tickets/${widget.uid}/$cle/facture').get()).exists) {
        throw 'ce ticket est déjà facturé';
      }
      final compteur = await base('compteurs/facture').runTransaction(
          (v) => Transaction.success(((v as num?)?.toInt() ?? 0) + 1));
      final rang = (compteur.snapshot.value as num).toInt();
      final d = DateTime.now();
      final numero = 'F-${d.year}-${rang.toString().padLeft(4, '0')}';
      final tps = taxable ? (base_ * 0.05).round() : 0;
      final tvq = taxable ? (base_ * 0.09975).round() : 0;
      final total = base_ + tps + tvq;
      final r = reglages!;
      final texte = [
        'FACTURE $numero',
        valeur(r, 'entreprise'),
        valeur(r, 'adresse'),
        'Date : ${jourTexte(d)}',
        'Client : ${nom.text.trim()}',
        '',
        detail.text.trim(),
        '',
        'Sous-total : ${argent(base_)}',
        if (taxable) 'TPS (5 %) no ${valeur(r, 'tps')} : ${argent(tps)}',
        if (taxable) 'TVQ (9,975 %) no ${valeur(r, 'tvq')} : ${argent(tvq)}',
        'TOTAL : ${argent(total)}',
        if (valeur(r, 'paiement').isNotEmpty) '\n${valeur(r, 'paiement')}',
      ].join('\n');
      final id = base('factures').push().key!;
      await FirebaseDatabase.instance.ref().update({
        'factures/$id': {
          'numero': numero,
          'client': widget.uid,
          'nom': nom.text.trim(),
          'date': jourTexte(d),
          'total': total,
          'statut': 'À payer',
          'texte': texte,
          if (cle != null) 'ticket': numeroTicket(cle),
        },
        'dossier/${widget.uid}/documents/$id': {
          'type': 'Facture',
          'titre': numero,
          'fait': texte,
          'montant': argent(total),
          'date': jourTexte(d),
          'statut': 'À payer',
        },
        if (cle != null) 'tickets/${widget.uid}/$cle/facture': numero,
      });
      // Copie par courriel, avec le même formulaire que les rapports.
      try {
        await http.post(Uri.base.resolve('/__forms.html'), body: {
          'form-name': 'rapport',
          'ticket': numero,
          'technicien': 'Facturation',
          'client': nom.text.trim(),
          'rapport': texte,
        }).timeout(const Duration(seconds: 20));
      } catch (e) {
        debugPrint('Copie de facture : $e');
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Facture $numero créée ✔')));
        Navigator.pop(context);
      }
      return;
    } catch (e) {
      message = 'La facture n’a pas été créée : $e';
    }
    if (mounted) setState(() => enCours = false);
  }

  @override
  Widget build(BuildContext context) => Page('Nouvelle facture', [
        if (!pret && message.isEmpty) const LinearProgressIndicator(),
        TextField(
            controller: nom,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Nom du client')),
        TextField(
            controller: detail,
            maxLength: 1500,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Détail')),
        TextField(
            controller: montant,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Montant avant taxes (\$)')),
        if (pret)
          Text(taxable
              ? 'La TPS et la TVQ seront ajoutées.'
              : 'Aucune taxe : les numéros de TPS et de TVQ sont vides.'),
        const SizedBox(height: 8),
        if (message.isNotEmpty) Text(message, textAlign: TextAlign.center),
        FilledButton(
            onPressed: enCours || !pret ? null : emettre,
            child: const Text('Créer la facture')),
      ]);
}

// Courriel de confirmation au client, par Google Apps Script.
// L’adresse du script est entrée par l’admin (« Courriel aux clients »).
const debutScript = 'https://script.google.com/macros/s/';

Future<void> envoyerConfirmation(String cle) async {
  try {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null || u.isAnonymous || !u.emailVerified) return;
    final url = '${(await base('contenu/courrielUrl').get()).value ?? ''}';
    if (!url.startsWith(debutScript)) return;
    // Texte simple : le navigateur n’exige pas d’autorisation préalable.
    await http
        .post(Uri.parse(url),
            body: jsonEncode({'cle': cle, 'jeton': await u.getIdToken()}))
        .timeout(const Duration(seconds: 30));
  } catch (e) {
    debugPrint('Confirmation : $e');
  }
}

class CourrielClients extends StatefulWidget {
  const CourrielClients({super.key});
  @override
  State<CourrielClients> createState() => _CourrielClientsState();
}

class _CourrielClientsState extends State<CourrielClients> {
  final url = TextEditingController();
  String message = '';

  @override
  void initState() {
    super.initState();
    lire();
  }

  Future<void> lire() async {
    try {
      final r = await base('contenu/courrielUrl').get();
      url.text = '${r.value ?? ''}';
    } catch (e) {
      if (mounted) setState(() => message = 'Adresse non lue : $e');
    }
  }

  @override
  void dispose() {
    url.dispose();
    super.dispose();
  }

  Future<void> enregistrer() async {
    final v = url.text.trim();
    if (v.isNotEmpty &&
        (!v.startsWith(debutScript) || !v.endsWith('/exec'))) {
      setState(() => message =
          'L’adresse doit commencer par $debutScript et finir par /exec.');
      return;
    }
    await tenter(context, () async {
      await base('contenu/courrielUrl').set(v.isEmpty ? null : v);
      if (mounted) setState(() => message = 'Enregistré ✔');
    });
  }

  @override
  Widget build(BuildContext context) => Page('Courriel aux clients', [
        const Text(
            'Colle ici l’adresse de l’application Web Google Apps Script. '
            'Laisse vide pour arrêter les courriels.',
            textAlign: TextAlign.center),
        TextField(
            controller: url,
            decoration:
                const InputDecoration(labelText: 'Adresse du script (/exec)')),
        const SizedBox(height: 8),
        if (message.isNotEmpty) Text(message, textAlign: TextAlign.center),
        FilledButton(
            onPressed: enregistrer, child: const Text('Enregistrer')),
      ]);
}

class MesFactures extends StatelessWidget {
  final String uid;
  const MesFactures(this.uid, {super.key});

  @override
  Widget build(BuildContext context) => SiTech(
      sinon: const PasEncore(),
      child: Builder(builder: contenuTech));

  Widget contenuTech(BuildContext context) => Page('Mes factures', [
        StreamBuilder(
          stream: base('dossier/$uid/documents').onValue,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Lecture impossible.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste = [
              for (final d in snap.data!.snapshot.children)
                if (valeur(d, 'type') == 'Facture') d
            ].reversed.toList();
            if (liste.isEmpty) {
              return const Text('Aucune facture pour le moment.');
            }
            final du = liste
                .where((d) => valeur(d, 'statut') == 'À payer')
                .fold(0, (s, d) {
              return s + (enCents(valeur(d, 'montant')) ?? 0);
            });
            return Column(children: [
              Card(
                child: ListTile(
                  leading: Icon(du == 0 ? Icons.check_circle : Icons.payments,
                      color: du == 0 ? Colors.green : Colors.amber),
                  title: Text(du == 0
                      ? 'Aucun solde à payer'
                      : 'Solde à payer : ${argent(du)}'),
                ),
              ),
              for (final d in liste)
                Card(
                  child: ExpansionTile(
                    initiallyExpanded: valeur(d, 'statut') == 'À payer',
                    title: Text(
                        '${valeur(d, 'titre')} · ${valeur(d, 'montant')}'),
                    subtitle: Text(
                        '${valeur(d, 'date')} · ${valeur(d, 'statut')}'),
                    childrenPadding: const EdgeInsets.all(12),
                    children: [
                      SelectableText(valeur(d, 'fait')),
                      const SizedBox(height: 12),
                      if (valeur(d, 'statut') == 'À payer') ...[
                        if (valeur(d, 'lien').startsWith('https://'))
                          FilledButton.icon(
                              icon: const Icon(Icons.lock),
                              label: const Text('Payer en ligne'),
                              onPressed: () => launchUrl(
                                  Uri.parse(valeur(d, 'lien'))))
                        else
                          const Text(
                              'Suis les instructions de paiement indiquées sur la facture.',
                              textAlign: TextAlign.center),
                        const Text(
                            'La facture passe à « Payée » après vérification par l’équipe.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12)),
                      ],
                      TextButton.icon(
                          icon: const Icon(Icons.copy),
                          label: const Text('Copier la facture'),
                          onPressed: () => Clipboard.setData(
                              ClipboardData(text: valeur(d, 'fait')))),
                    ],
                  ),
                ),
            ]);
          },
        ),
      ]);
}

// Rappel sur l’accueil quand une facture est à payer.
class AlerteFactures extends StatelessWidget {
  const AlerteFactures({super.key});
  @override
  Widget build(BuildContext context) => SiTech(
      child: Builder(builder: contenuTech));

  Widget contenuTech(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final u = FirebaseAuth.instance.currentUser;
        if (u == null || u.isAnonymous) return const SizedBox.shrink();
        return StreamBuilder(
          stream: base('dossier/${u.uid}/documents').onValue,
          builder: (context, snap) {
            final n = snap.data?.snapshot.children
                    .where((d) =>
                        valeur(d, 'type') == 'Facture' &&
                        valeur(d, 'statut') == 'À payer')
                    .length ??
                0;
            if (n == 0) return const SizedBox.shrink();
            return Card(
              child: ListTile(
                leading: const Icon(Icons.payments, color: Colors.amber),
                title: Text(n == 1
                    ? '1 facture à payer'
                    : '$n factures à payer'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => aller(context, MesFactures(u.uid)),
              ),
            );
          },
        );
      },
    );
  }
}

// « Demander une solution » : réponse gratuite publiée pour tous,
// ou proposition d’un technicien si le problème est plus complexe.
class DemanderSolution extends StatefulWidget {
  const DemanderSolution({super.key});
  @override
  State<DemanderSolution> createState() => _DemanderSolutionState();
}

class _DemanderSolutionState extends State<DemanderSolution> {
  final titre = TextEditingController();
  final details = TextEditingController();
  String message = '', recherche = '';
  bool enCours = false;

  @override
  void dispose() {
    titre.dispose();
    details.dispose();
    super.dispose();
  }

  Future<void> envoyer() async {
    final uid = monUid();
    if (uid == null || titre.text.trim().isEmpty) {
      setState(() => message = 'Écris ta question.');
      return;
    }
    setState(() => enCours = true);
    try {
      await base('questions/$uid').push().set({
        'titre': titre.text.trim(),
        'details': details.text.trim(),
        'date': jourTexte(DateTime.now()),
        'statut': 'En attente',
      }).timeout(const Duration(seconds: 15));
      // Avis à l’équipe par courriel (formulaire « rapport » de Netlify).
      try {
        await http.post(Uri.base.resolve('/__forms.html'), body: {
          'form-name': 'rapport',
          'ticket': 'Nouvelle question',
          'technicien': '',
          'client': '',
          'rapport': '${titre.text.trim()}\n\n${details.text.trim()}',
        }).timeout(const Duration(seconds: 20));
      } catch (e) {
        debugPrint('Courriel : $e');
      }
      titre.clear();
      details.clear();
      message = 'Question envoyée ✔ La réponse apparaîtra ici.';
    } catch (e) {
      message = 'L’envoi a échoué. Réessaie.';
    }
    if (mounted) setState(() => enCours = false);
  }

  Widget maQuestion(BuildContext context, DataSnapshot d) {
    final statut = valeur(d, 'statut');
    return Card(
      child: ExpansionTile(
        title: Text(valeur(d, 'titre')),
        subtitle: Text(statut == 'Technicien'
            ? 'Un technicien est recommandé'
            : statut == 'Publiée'
                ? 'Solution publiée ✔'
                : 'En attente de réponse'),
        childrenPadding: const EdgeInsets.all(12),
        children: [
          if (valeur(d, 'reponse').isNotEmpty)
            SelectableText(valeur(d, 'reponse')),
          if (statut == 'Technicien') ...[
            const SizedBox(height: 8),
            SiTech(
                child: FilledButton.icon(
                    icon: const Icon(Icons.support_agent),
                    label: const Text('Demander un technicien'),
                    onPressed: () => aller(
                        context,
                        Formulaire('Question générale',
                            description: valeur(d, 'titre'))))),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Page('Demander une solution', [
        const Text(
            'Pose ta question. Si le problème est simple, la solution est publiée gratuitement pour tous. Sinon, nous te proposerons un technicien.',
            textAlign: TextAlign.center),
        const SizedBox(height: 12),
        SelonMembre((membre) {
          final uid = monUid();
          if (!membre || uid == null) {
            return FilledButton(
                onPressed: () => aller(context, const Compte()),
                child: const Text('Crée un compte gratuit pour demander'));
          }
          return Column(children: [
            TextField(
                controller: titre,
                maxLength: 150,
                decoration: const InputDecoration(labelText: 'Ta question')),
            TextField(
                controller: details,
                maxLength: 1500,
                maxLines: 4,
                decoration: const InputDecoration(
                    labelText: 'Détails (sans mot de passe)')),
            if (message.isNotEmpty)
              Text(message, textAlign: TextAlign.center),
            FilledButton(
                onPressed: enCours ? null : envoyer,
                child: const Text('Envoyer ma question')),
            const Divider(height: 32),
            const Text('Mes questions',
                style: TextStyle(fontWeight: FontWeight.bold)),
            elements('questions/$uid', 'Aucune question pour le moment.',
                (d) => maQuestion(context, d)),
          ]);
        }),
        const Divider(height: 32),
        const Text('Solutions publiées',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        TextField(
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search), labelText: 'Chercher'),
            onChanged: (v) =>
                setState(() => recherche = v.trim().toLowerCase())),
        if (firebaseOk)
          elements('solutionsPubliques', 'Aucune solution publiée.', (d) {
            final t = '${valeur(d, 'titre')} ${valeur(d, 'solution')}';
            if (!t.toLowerCase().contains(recherche)) {
              return const SizedBox.shrink();
            }
            return Card(
              child: ExpansionTile(
                leading: const Icon(Icons.lightbulb),
                title: Text(valeur(d, 'titre')),
                childrenPadding: const EdgeInsets.all(12),
                children: [
                  SelectableText(valeur(d, 'solution')),
                  FutureBuilder(
                      future: estAdmin(),
                      builder: (context, a) => a.data != true
                          ? const SizedBox.shrink()
                          : TextButton.icon(
                              icon: const Icon(Icons.delete),
                              label: const Text('Retirer'),
                              onPressed: () =>
                                  tenter(context, () => d.ref.remove()))),
                ],
              ),
            );
          }),
      ]);
}

class QuestionsEquipe extends StatelessWidget {
  const QuestionsEquipe({super.key});
  @override
  Widget build(BuildContext context) => Page('Questions à répondre', [
        StreamBuilder(
          stream: base('questions').onValue,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste = [
              for (final c in snap.data!.snapshot.children)
                for (final d in c.children)
                  if (valeur(d, 'statut') == 'En attente') (c.key!, d)
            ];
            if (liste.isEmpty) return const Text('Aucune question en attente.');
            return Column(children: [
              for (final (uid, d) in liste)
                Card(
                  child: ListTile(
                    title: Text(valeur(d, 'titre')),
                    subtitle: Text(
                        '${valeur(d, 'date')}\n${valeur(d, 'details')}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => aller(
                        context,
                        RepondreQuestion(uid, d.key!, valeur(d, 'titre'),
                            valeur(d, 'details'))),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

class RepondreQuestion extends StatefulWidget {
  final String uid, cle, question, details;
  const RepondreQuestion(this.uid, this.cle, this.question, this.details,
      {super.key});
  @override
  State<RepondreQuestion> createState() => _RepondreQuestionState();
}

class _RepondreQuestionState extends State<RepondreQuestion> {
  late final titre = TextEditingController(text: widget.question);
  final reponse = TextEditingController();
  String message = '';
  bool enCours = false;
  String? categorie; // où ranger aussi la solution (admin seulement)
  late final Future<bool> admin = estAdmin();

  @override
  void dispose() {
    titre.dispose();
    reponse.dispose();
    super.dispose();
  }

  Future<void> repondre(bool publier) async {
    if (reponse.text.trim().isEmpty || titre.text.trim().isEmpty) {
      setState(() => message = 'Écris le titre et la réponse.');
      return;
    }
    setState(() => enCours = true);
    try {
      final chemin = 'questions/${widget.uid}/${widget.cle}';
      // La question a pu être supprimée avec le compte.
      if (!(await base(chemin).get()).exists) {
        throw 'cette question n’existe plus';
      }
      await FirebaseDatabase.instance.ref().update({
        '$chemin/statut': publier ? 'Publiée' : 'Technicien',
        '$chemin/reponse': reponse.text.trim(),
        // Ni nom ni détails du client dans la version publique.
        if (publier)
          'solutionsPubliques/${widget.cle}': {
            'titre': titre.text.trim(),
            'solution': reponse.text.trim(),
            'date': jourTexte(DateTime.now()),
          },
        if (publier && categorie != null)
          'contenu/solutions/${cleContenu(categorie!)}': {
            'modifie': true,
            'liste': [
              ...fichesAdmin(categorie!),
              {
                'titre': titre.text.trim(),
                'texte': reponse.text.trim(),
                'lien': '',
                'masque': false,
              },
            ],
          },
      });
      if (mounted) Navigator.pop(context);
      return;
    } catch (e) {
      message = 'La réponse n’a pas été enregistrée : $e';
    }
    if (mounted) setState(() => enCours = false);
  }

  @override
  Widget build(BuildContext context) => Page('Répondre', [
        SelectableText('${widget.question}\n\n${widget.details}'),
        const SizedBox(height: 12),
        TextField(
            controller: titre,
            maxLength: 150,
            decoration: const InputDecoration(
                labelText: 'Titre public (retire tout nom ou numéro)')),
        TextField(
            controller: reponse,
            maxLength: 3000,
            maxLines: 8,
            decoration: const InputDecoration(labelText: 'Réponse')),
        FutureBuilder(
            future: admin,
            builder: (context, a) => a.data != true
                ? const SizedBox.shrink()
                : DropdownButtonFormField<String?>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Ajouter aussi dans'),
                    items: [
                      const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Seulement « Solutions publiées »')),
                      for (final c in categories)
                        DropdownMenuItem<String?>(value: c, child: Text(c)),
                    ],
                    onChanged: (v) => categorie = v)),
        const SizedBox(height: 12),
        if (message.isNotEmpty) Text(message, textAlign: TextAlign.center),
        FilledButton.icon(
            icon: const Icon(Icons.public),
            label: const Text('Simple : publier gratuitement pour tous'),
            onPressed: enCours ? null : () => repondre(true)),
        const SizedBox(height: 8),
        SiTech(
            child: OutlinedButton.icon(
            icon: const Icon(Icons.support_agent),
            label: const Text('Complexe : proposer un technicien'),
            onPressed: enCours ? null : () => repondre(false))),
      ]);
}

class Devenir extends StatefulWidget {
  const Devenir({super.key});
  @override
  State<Devenir> createState() => _DevenirState();
}

class _DevenirState extends State<Devenir> {
  final texte = TextEditingController();
  String message = '';

  @override
  void dispose() {
    texte.dispose();
    super.dispose();
  }

  Future<void> envoyer() async {
    if (texte.text.trim().isEmpty) {
      setState(() => message = 'Décris tes compétences.');
      return;
    }
    try {
      await base('candidatures/${monUid()}').set({
        'email': FirebaseAuth.instance.currentUser!.email,
        'competences': texte.text.trim(),
      });
      if (mounted) setState(() => message = 'Candidature envoyée ✔');
    } catch (_) {
      if (mounted) setState(() => message = 'L’envoi a échoué.');
    }
  }

  @override
  Widget build(BuildContext context) => SiTech(
      sinon: const PasEncore(),
      child: Builder(builder: contenuTech));

  Widget contenuTech(BuildContext context) => Page('Devenir technicien', [
        TextField(
          controller: texte,
          maxLines: 6,
          decoration: const InputDecoration(
              labelText: 'Compétences, expérience et région',
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        Text(message),
        FilledButton(
            onPressed: envoyer, child: const Text('Envoyer ma candidature')),
      ]);
}

class Candidatures extends StatelessWidget {
  const Candidatures({super.key});
  @override
  Widget build(BuildContext context) => Page('Candidatures', [
        StreamBuilder(
          stream: base('candidatures').onValue,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            return Column(children: [
              for (final c in snap.data!.snapshot.children)
                Card(
                  child: ListTile(
                    title: Text('${c.child('email').value}'),
                    subtitle: Text('${c.child('competences').value}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        tooltip: 'Accepter',
                        icon: const Icon(Icons.check),
                        onPressed: () async {
                          await base('users/${c.key}')
                              .update({'role': 'tech'});
                          await c.ref.remove();
                        },
                      ),
                      IconButton(
                        tooltip: 'Refuser',
                        icon: const Icon(Icons.close),
                        onPressed: () => c.ref.remove(),
                      ),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

class Partager extends StatelessWidget {
  const Partager({super.key});
  static const message =
      'Essaie RépareToi pour régler tes problèmes informatiques : https://reparetoi.netlify.app/';
  @override
  Widget build(BuildContext context) => Page('Recommander à un ami', [
        const SelectableText(message),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () async {
            await Clipboard.setData(const ClipboardData(text: message));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Message copié')));
          },
          child: const Text('Copier le message'),
        ),
        TextButton(
          onPressed: () => launchUrl(Uri.parse(
              'mailto:?subject=R%C3%A9pareToi&body=${Uri.encodeComponent(message)}')),
          child: const Text('Envoyer par courriel'),
        ),
      ]);
}

class ListeTech extends StatelessWidget {
  final String mode;
  const ListeTech(this.mode, {super.key});

  static const titres = {
    'cours': 'Demandes en cours',
    'distance': 'Soutien à distance',
    'faites': 'Demandes faites',
    'corriges': 'Problèmes corrigés',
  };

  bool garder(DataSnapshot d) {
    final fini = d.child('statut').value == 'Terminée';
    final pris = d.child('tech').value;
    if (!fini &&
        pris != null &&
        pris != FirebaseAuth.instance.currentUser?.uid) {
      return false;
    }
    return switch (mode) {
      'cours' => !fini,
      'distance' => !fini && d.child('type').value == 'à distance',
      _ => fini,
    };
  }

  String lire(DataSnapshot d, String cle) => '${d.child(cle).value ?? ''}';

  @override
  Widget build(BuildContext context) => Page(titres[mode]!, [
        if (mode == 'distance')
          const Card(
            child: ListTile(
              leading: Icon(Icons.info),
              title: Text('Assistance rapide de Windows'),
              subtitle: Text(
                  'Ctrl + Windows + Q sur les deux ordinateurs. Contacte le client toi-même et obtiens son accord avant de prendre le contrôle.'),
            ),
          ),
        StreamBuilder(
          stream: base('demandes').onValue,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste = [
              for (final client in snap.data!.snapshot.children)
                for (final d in client.children)
                  if (garder(d)) d
            ];
            if (liste.isEmpty) return const Text('Rien pour le moment.');
            return Column(children: [
              for (final d in liste)
                Card(
                  child: ListTile(
                    onTap: () => aller(context,
                        FicheTicket(d.ref.parent!.key!, d.key!)),
                    title: Text(mode == 'corriges'
                        ? '${numeroTicket(d.key!)} · ${lire(d, 'service')}'
                        : '${numeroTicket(d.key!)} · ${lire(d, 'service')} : ${lire(d, 'statut')}'),
                    subtitle: Text(mode == 'corriges'
                        ? 'Problème : ${lire(d, 'description')}\nSolution : ${lire(d, 'solution')}\n${corrigePar(d)}'
                        : '${lire(d, 'date')} · ${lire(d, 'type')}\n${lire(d, 'nom')} · ${lire(d, 'contact')}\n${lire(d, 'description')}'
                            '${mode == 'faites' ? '\n${corrigePar(d)}' : ''}'),
                    leading: mode == 'corriges'
                        ? null
                        : IconButton(
                            tooltip: 'Dossier du client',
                            icon: const Icon(Icons.folder_shared),
                            onPressed: () => aller(context,
                                DossierClient(d.ref.parent!.key!)),
                          ),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

class BandeauAnnonce extends StatefulWidget {
  const BandeauAnnonce({super.key});
  @override
  State<BandeauAnnonce> createState() => _BandeauAnnonceState();
}

class _BandeauAnnonceState extends State<BandeauAnnonce> {
  String masque = '';
  late final flux = firebaseOk ? base('annonce').onValue : null;

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: flux,
        builder: (context, snap) {
          final d = snap.data?.snapshot;
          final texte = '${d?.child('texte').value ?? ''}';
          if (texte.isEmpty || texte == masque) return const SizedBox.shrink();
          final alerte = d?.child('alerte').value == true;
          return Card(
            color: alerte
                ? Theme.of(context).colorScheme.errorContainer
                : Theme.of(context).colorScheme.primaryContainer,
            child: ListTile(
              leading: Icon(alerte ? Icons.warning_amber : Icons.info),
              title: Text(texte),
              trailing: IconButton(
                tooltip: 'Masquer',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => masque = texte),
              ),
            ),
          );
        },
      );
}

class AnnonceAdmin extends StatefulWidget {
  const AnnonceAdmin({super.key});
  @override
  State<AnnonceAdmin> createState() => _AnnonceAdminState();
}

class _AnnonceAdminState extends State<AnnonceAdmin> {
  final texte = TextEditingController();
  bool alerte = false;
  String message = '';

  @override
  void initState() {
    super.initState();
    charger();
  }

  Future<void> charger() async {
    try {
      final d = await base('annonce').get();
      if (mounted && d.exists) {
        setState(() {
          texte.text = '${d.child('texte').value ?? ''}';
          alerte = d.child('alerte').value == true;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    texte.dispose();
    super.dispose();
  }

  Future<void> ecrireAnnonce(bool publier) async {
    if (publier && texte.text.trim().isEmpty) {
      setState(() => message = 'Écris un message.');
      return;
    }
    try {
      if (publier) {
        await base('annonce')
            .set({'texte': texte.text.trim(), 'alerte': alerte});
      } else {
        await base('annonce').remove();
        texte.clear();
      }
      if (mounted) {
        setState(() => message =
            publier ? 'Bannière publiée ✔' : 'Bannière retirée ✔');
      }
    } catch (_) {
      if (mounted) setState(() => message = 'Échec. Vérifie les règles.');
    }
  }

  @override
  Widget build(BuildContext context) => Page('Bannière « À savoir »', [
        TextField(
          controller: texte,
          maxLength: 120,
          maxLines: 2,
          decoration: const InputDecoration(
              labelText: 'Message', border: OutlineInputBorder()),
        ),
        SwitchListTile(
          title: const Text('Alerte (rouge)'),
          value: alerte,
          onChanged: (v) => setState(() => alerte = v),
        ),
        Text(message),
        FilledButton(
            onPressed: () => ecrireAnnonce(true),
            child: const Text('Publier')),
        TextButton(
            onPressed: () => ecrireAnnonce(false),
            child: const Text('Retirer la bannière')),
      ]);
}

const champsInfos = {
  'delai': 'Temps de réponse habituel (ex. environ 1 h)',
  'services': 'État des services (Internet, courriel…)',
  'semaine': 'Problème de la semaine',
  'regles': 'Problèmes réglés ce mois-ci (vrai nombre)',
};

class InfosDuJour extends StatefulWidget {
  const InfosDuJour({super.key});
  @override
  State<InfosDuJour> createState() => _InfosDuJourState();
}

class _InfosDuJourState extends State<InfosDuJour> {
  late final flux = firebaseOk ? base('annonce/infos').onValue : null;

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: flux,
        builder: (context, snap) {
          String lire(String c) =>
              '${snap.data?.snapshot.child(c).value ?? ''}';
          final lignes = [
            if (lire('delai').isNotEmpty) 'Réponse : ${lire('delai')}',
            if (lire('services').isNotEmpty) 'Services : ${lire('services')}',
            if (lire('semaine').isNotEmpty) 'Cette semaine : ${lire('semaine')}',
            if (lire('regles').isNotEmpty)
              'Réglés ce mois-ci : ${lire('regles')}',
          ];
          if (lignes.isEmpty) return const SizedBox.shrink();
          return Card(
            child: ExpansionTile(
              title: const Text('Infos du jour'),
              childrenPadding: const EdgeInsets.all(12),
              children: [for (final l in lignes) Text(l)],
            ),
          );
        },
      );
}

class InfosAdmin extends StatefulWidget {
  const InfosAdmin({super.key});
  @override
  State<InfosAdmin> createState() => _InfosAdminState();
}

class _InfosAdminState extends State<InfosAdmin> {
  final champs = {
    for (final c in champsInfos.keys) c: TextEditingController()
  };
  String message = '';

  @override
  void initState() {
    super.initState();
    base('annonce/infos').get().then((d) {
      if (!mounted) return;
      for (final c in champs.entries) {
        c.value.text = '${d.child(c.key).value ?? ''}';
      }
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in champs.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> publier() async {
    try {
      await base('annonce/infos').set({
        for (final c in champs.entries) c.key: c.value.text.trim()
      });
      if (mounted) setState(() => message = 'Publié ✔');
    } catch (_) {
      if (mounted) setState(() => message = 'Échec. Vérifie les règles.');
    }
  }

  @override
  Widget build(BuildContext context) => Page('Infos du jour', [
        for (final c in champsInfos.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: champs[c.key],
              decoration: InputDecoration(
                  labelText: c.value, border: const OutlineInputBorder()),
            ),
          ),
        Text(message),
        FilledButton(onPressed: publier, child: const Text('Publier')),
      ]);
}

class Recherche extends StatefulWidget {
  const Recherche({super.key});
  @override
  State<Recherche> createState() => _RechercheState();
}

class _RechercheState extends State<Recherche> {
  final saisie = TextEditingController();
  String q = '';

  @override
  void dispose() {
    saisie.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final demandes = motsCherches(q);
    final trouves = demandes.isEmpty ? <Resultat>[] : chercher(demandes);
    return Column(children: [
      TextField(
        controller: saisie,
        onChanged: (v) => setState(() => q = v),
        decoration: const InputDecoration(
            labelText: 'Quel est ton problème ?',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder()),
      ),
      if (demandes.isNotEmpty) ...[
        for (final r in trouves)
          option(context, r.icone, r.titre, r.page()),
        if (trouves.isEmpty)
          const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                  'Nous n’avons pas encore la réponse à ce problème dans le site.')),
        const SizedBox(height: 8),
        SiTech(
            child: FilledButton.icon(
          icon: const Icon(Icons.edit_note),
          label: Text(trouves.isEmpty
              ? 'Ouvrir une demande pour ce problème'
              : 'Ce n’est pas ça ? Ouvrir une demande'),
          onPressed: () => aller(context,
              Formulaire('Question générale', description: q.trim())),
        )),
      ],
    ]);
  }
}

class Resultat {
  final String titre, cles, texte;
  final IconData icone;
  final Widget Function() page;
  const Resultat(this.titre, this.icone, this.page,
      {this.cles = '', this.texte = ''});
}

String simplifier(String t) {
  const avec = 'àâäéèêëîïôöùûüç';
  const sans = 'aaaeeeeiioouuuc';
  var r = t.toLowerCase();
  for (var i = 0; i < avec.length; i++) {
    r = r.replaceAll(avec[i], sans[i]);
  }
  return r.replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
}

// Retire les petits mots qui ne décrivent pas le problème.
List<String> motsCherches(String q) {
  const vides = {
    'mon', 'mes', 'ton', 'les', 'des', 'une', 'est', 'sont', 'pas', 'plus',
    'que', 'qui', 'quoi', 'comment', 'pourquoi', 'avec', 'sans', 'pour',
    'sur', 'dans', 'fait', 'faire', 'peux', 'veux', 'marche', 'fonctionne',
    'probleme', 'aide', 'jai', 'suis', 'tres', 'trop', 'bien', 'quand',
    'depuis', 'ordi', 'ordinateur', 'capable', 'rien', 'tout', 'elle',
  };
  return [
    for (final m in simplifier(q).split(' '))
      if (m.length > 2 && !vides.contains(m)) m
  ];
}

List<Resultat> contenu() => [
      for (final (nom, cles) in const [
        ('Internet / Wi-Fi', 'internet wifi wi-fi réseau modem routeur connexion'),
        ('Imprimante', 'imprimante impression imprime imprimer'),
        ('Ordinateur lent', 'lent lenteur gèle fige rame disque ssd démarre'),
        ('Virus / piratage', 'virus piratage piraté pirate arnaque publicité popup'),
        ('Installation', 'installation installer pilote driver brancher'),
      ])
        Resultat(nom, Icons.build, () => Solutions(nom),
            cles: cles,
            texte: fiches(nom)
                .map((x) => '${x.titre} ${x.texte}')
                .join(' ')),
      for (final t in fiches('Top 10 Windows'))
        Resultat(t.titre, Icons.window, () => const TopWindows(),
            texte: t.texte),
      for (final a in fiches('Trucs et astuces'))
        Resultat(a.titre, Icons.lightbulb, () => const Astuces(),
            texte: a.texte),
      for (final f in Donnees.fiches)
        Resultat(f.$2, f.$1, () => const Donnees(), texte: f.$3),
      for (final c in coursFacebook)
        Resultat(c.titre, Icons.school, () => const Formation(),
            texte: c.texte),
      for (final c in cours2fa)
        Resultat(c.titre, Icons.school, () => const Formation(),
            texte: c.texte),
      for (final c in coursVpn)
        Resultat(c.titre, Icons.vpn_lock, () => const Formation(vpn: true),
            cles: 'vpn', texte: c.texte),
      Resultat('Choisir son routeur', Icons.router, () => const Routeur(),
          cles: 'routeur wifi signal vitesse mesh'),
      Resultat('Test de vitesse', Icons.network_check,
          () => const TestVitesse(), cles: 'vitesse débit test internet lent'),
      Resultat('Trouver ma cartouche', Icons.format_color_fill,
          () => const Cartouche(), cles: 'cartouche encre toner'),
      Resultat('C’est quoi mon ordi ?', Icons.info, () => const MonOrdi(),
          cles: 'specs processeur mémoire ram modèle espace'),
      Resultat('État des réseaux', Icons.cell_tower, () => const Reseaux(),
          cles: 'panne videotron bell telus rogers fizz cogeco koodo virgin'),
    ];

// Tous les mots doivent être présents (début de mot). Le titre compte plus.
List<Resultat> chercher(List<String> mots) {
  // « imprime », « imprimante » et « impression » partagent leur début.
  String racine(String m) => m.length > 6 ? m.substring(0, 6) : m;
  bool contient(String zone, String m) =>
      ' ${simplifier(zone)}'.contains(' ${racine(m)}');
  final notes = <(int, Resultat)>[];
  for (final r in contenu()) {
    var note = 0, manque = false;
    for (final m in mots) {
      if (contient('${r.titre} ${r.cles}', m)) {
        note += 3;
      } else if (contient(r.texte, m)) {
        note += 1;
      } else {
        manque = true;
      }
    }
    if (!manque) notes.add((note, r));
  }
  notes.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final n in notes.take(5)) n.$2];
}

class Contact extends StatelessWidget {
  final String service;
  const Contact(this.service, {super.key});
  @override
  Widget build(BuildContext context) => SiTech(
      sinon: const PasEncore(),
      child: Builder(builder: contenuTech));

  Widget contenuTech(BuildContext context) => Membres(
      () => Page('Demander de l’aide', [
        option(context, Icons.edit_note, 'Remplir une demande',
            Formulaire(service)),
        if (firebaseOk && FirebaseAuth.instance.currentUser != null)
          option(context, Icons.chat, 'Clavarder avec un technicien',
              Clavardage(FirebaseAuth.instance.currentUser!.uid)),
        if (firebaseOk)
          StreamBuilder(
            stream: base('techs').onValue,
            builder: (context, snap) => Text(
                (snap.data?.snapshot.children.isNotEmpty ?? false)
                    ? '🟢 Un technicien est en ligne'
                    : 'Clavardage : laisse un message, réponse plus tard',
                textAlign: TextAlign.center),
          ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.facebook),
            title: const Text('Nous contacter sur Facebook'),
            onTap: () => ouvrirLien(context, facebookRsl),
          ),
        ),
      ]));
}

class Clavardage extends StatefulWidget {
  final String uid;
  final bool technicien;
  const Clavardage(this.uid, {this.technicien = false, super.key});
  @override
  State<Clavardage> createState() => _ClavardageState();
}

class _ClavardageState extends State<Clavardage> {
  final texte = TextEditingController();
  late final flux = base('chats/${widget.uid}/messages').onValue;
  StreamSubscription<DatabaseEvent>? lecture;
  final prenom = TextEditingController();

  Future<String> monNom() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null || u.isAnonymous) return prenom.text.trim();
    try {
      return '${(await base('users/${u.uid}/nom').get()).value ?? ''}';
    } catch (_) {
      return '';
    }
  }
  String erreur = '';

  @override
  void initState() {
    super.initState();
    if (widget.technicien) return;
    // Le client qui ouvre la messagerie marque les messages comme lus.
    lecture = base('chats/${widget.uid}/messages').onValue.listen((e) {
      var dernier = 0;
      for (final m in e.snapshot.children) {
        final date = m.child('date').value;
        if (m.child('de').value == 'tech' && date is int && date > dernier) {
          dernier = date;
        }
      }
      if (dernier > 0) {
        base('chats/${widget.uid}/lu').set(dernier).catchError((_) {});
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    lecture?.cancel();
    prenom.dispose();
    texte.dispose();
    super.dispose();
  }

  Future<void> envoyer() async {
    final m = texte.text.trim();
    if (m.isEmpty) return;
    try {
      final nom = widget.technicien ? '' : await monNom();
      await base('chats/${widget.uid}/messages').push().set({
        if (nom.isNotEmpty) 'nom': nom,
        'date': ServerValue.timestamp,
        'texte': m,
        'de': widget.technicien ? 'tech' : 'client',
      });
      texte.clear();
      if (mounted) setState(() => erreur = '');
    } catch (_) {
      if (mounted) setState(() => erreur = 'Message non envoyé.');
    }
  }

  @override
  Widget build(BuildContext context) => Page('Messagerie', [
        const Text('N’écris aucun mot de passe ni code de vérification.'),
        if (!widget.technicien) ...[
          const BandeauTech(),
          if (monUid() == null)
            TextField(
                controller: prenom,
                maxLength: 40,
                decoration: const InputDecoration(
                    labelText: 'Ton prénom (facultatif)')),
        ],
        StreamBuilder(
          stream: flux,
          builder: (context, snap) => Column(children: [
            for (final d
                in snap.data?.snapshot.children ?? const <DataSnapshot>[])
              Align(
                alignment:
                    (d.child('de').value == 'tech') == widget.technicien
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                        '${d.child('de').value == 'tech' ? 'Technicien' : 'Client'} : ${d.child('texte').value}'),
                  ),
                ),
              ),
          ]),
        ),
        TextField(
          controller: texte,
          maxLength: 1000,
          onSubmitted: (_) => envoyer(),
          decoration: InputDecoration(
            labelText: 'Ton message',
            suffixIcon: IconButton(
                icon: const Icon(Icons.send), onPressed: envoyer),
          ),
        ),
        Text(erreur),
      ]);
}

class Conversations extends StatelessWidget {
  const Conversations({super.key});
  @override
  Widget build(BuildContext context) => Page('Messagerie', [
        StreamBuilder(
          stream: base('chats').onValue,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste = [
              for (final c in snap.data!.snapshot.children)
                if (c.child('messages').children.isNotEmpty) c
            ];
            if (liste.isEmpty) return const Text('Aucun message.');
            return Column(children: [
              for (final c in liste)
                Card(
                  child: ListTile(
                    title: Text(
                        '${nomDuChat(c)} : ${c.child('messages').children.last.child('texte').value}'),
                    subtitle: Text(
                        c.child('messages').children.last.child('de').value ==
                                'client'
                            ? 'En attente de réponse'
                            : 'Répondu'),
                    onTap: () => aller(
                        context, Clavardage(c.key!, technicien: true)),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

const coursFacebook = <Solution>[
  Solution('Récupérer un compte Facebook',
      '1. Utilise un appareil et un navigateur où tu t’es déjà connecté.\n'
      '2. Va sur facebook.com/hacked (compte piraté) ou facebook.com/login/identify (mot de passe oublié).\n'
      '3. Suis les étapes. Sécurise aussi le courriel lié au compte.\n'
      '4. Une fois rentré : change le mot de passe, retire les courriels et numéros inconnus, déconnecte les appareils inconnus.\n'
      'Ne paie jamais quelqu’un qui promet de récupérer ton compte.',
      'https://www.facebook.com/hacked'),
  Solution('Ajouter une adresse de secours sur Facebook',
      '1. Ouvre les Paramètres, puis l’Espace Comptes (ou Compte Meta).\n'
      '2. Informations personnelles, puis Coordonnées.\n'
      '3. Ajouter un nouveau contact, puis Courriel.\n'
      '4. Confirme avec le code reçu.\n'
      'Le nom des menus peut varier.'),
];

const cours2fa = <Solution>[
  Solution('Pourquoi activer la double vérification ?',
      'En plus du mot de passe, on te demande une deuxième preuve : un code, une approbation ou une clé. Un pirate qui a seulement ton mot de passe reste donc bloqué.\n\n'
      'Une application d’authentification ou une clé d’accès protège mieux qu’un texto. Garde les codes de secours en lieu sûr et ne les donne à personne.'),
  Solution('Google / Gmail',
      'Compte Google, Sécurité et connexion, Validation en deux étapes.',
      'https://myaccount.google.com/security'),
  Solution('Microsoft / Outlook',
      'Compte Microsoft, Sécurité, gestion de la connexion, puis Vérification en deux étapes.',
      'https://account.microsoft.com/security'),
  Solution('Facebook et Instagram',
      'Espace Comptes (ou Compte Meta), Mot de passe et sécurité, Authentification à deux facteurs. Choisis le compte et la méthode.'),
  Solution('Apple',
      'Sur iPhone : Réglages, ton nom, Connexion et sécurité, Identification à deux facteurs.'),
];

const coursVpn = <Solution>[
  Solution('VPN de travail ou VPN commercial ?',
      'VPN de travail (de bureau) : relie ton ordinateur au réseau de ton employeur pour accéder aux fichiers et logiciels. L’employeur le configure.\n\n'
      'VPN commercial : service payant ou gratuit qui fait passer ta connexion par ses serveurs. Il masque ton adresse IP aux sites et protège le trajet sur un Wi-Fi public. Il ne bloque pas les arnaques et ne rend pas anonyme.'),
  Solution('Effet sur la connexion et la vitesse',
      'Le VPN chiffre les données et ajoute un détour. La vitesse baisse souvent et le délai augmente.\n\n'
      'Elle varie selon la distance du serveur, son achalandage, ton Wi-Fi, la puissance de l’appareil et ton forfait. Pour comparer, fais le test de vitesse avec et sans VPN, si ton employeur le permet.'),
  Solution('Forfait recommandé pour le télétravail avec VPN',
      'Minimum suggéré par RépareToi : 50 Mb/s en téléchargement et 10 Mb/s en envoi, pour une personne.\n\n'
      'Avec appels vidéo fréquents, gros fichiers ou plusieurs personnes : 100 Mb/s et 20 Mb/s ou plus. Vérifie aussi les exigences de ton employeur.'),
];

class Formation extends StatelessWidget {
  final bool vpn;
  const Formation({this.vpn = false, super.key});

  Widget fiche(BuildContext context, Solution x) => Card(
        child: ExpansionTile(
          title: Text(x.titre),
          initiallyExpanded: vpn,
          childrenPadding: const EdgeInsets.all(16),
          children: [
            Text(x.texte),
            if (x.lien != null)
              TextButton(
                onPressed: () => ouvrirLien(context, x.lien!),
                child: const Text('Ouvrir le site officiel'),
              ),
          ],
        ),
      );

  Widget titre(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(t,
            style:
                const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) => Page(vpn ? 'VPN' : 'Formation', [
        if (!vpn) ...[
          titre('Compte Facebook'),
          for (final x in coursFacebook) fiche(context, x),
          titre('Double vérification'),
          for (final x in cours2fa) fiche(context, x),
          titre('VPN'),
        ],
        for (final x in coursVpn) fiche(context, x),
        option(context, Icons.support_agent, 'Demander une formation',
            const Contact('Formation')),
      ]);
}

class AlerteDemandes extends StatelessWidget {
  const AlerteDemandes({super.key});
  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final u = FirebaseAuth.instance.currentUser;
        if (u == null || u.isAnonymous) return const SizedBox.shrink();
        return StreamBuilder(
          stream: base('users/${u.uid}').onValue,
          builder: (context, profil) => FutureBuilder(
            future: base('admins/${u.uid}').get(),
            builder: (context, admin) {
              final p = profil.data?.snapshot;
              final estAdmin = admin.data?.value == true;
              final estTech = p?.child('role').value == 'tech' &&
                  p?.child('actif').value != false &&
                  u.emailVerified;
              if (!estTech && !estAdmin) return const SizedBox.shrink();
              return StreamBuilder(
                stream: base('demandes').onValue,
                builder: (context, snap) {
                  if (!snap.hasData) return const SizedBox.shrink();
                  var n = 0;
                  for (final client in snap.data!.snapshot.children) {
                    for (final d in client.children) {
                      if (d.child('statut').value == 'Reçue') n++;
                    }
                  }
                  return Card(
                    child: ListTile(
                      leading: Badge(
                        isLabelVisible: n > 0,
                        label: Text('$n'),
                        child: const Icon(Icons.notifications, size: 32),
                      ),
                      title: Text(n == 0
                          ? 'Aucune demande à traiter'
                          : n == 1
                              ? '1 demande à traiter'
                              : '$n demandes à traiter'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => aller(
                          context,
                          const Tickets()),
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

const logoPng =
    'iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAbG0lEQVR42u2deZRd1XXmf/vce99YqpJKCIEGEJpQMwgMZnAsRSR2VnCbhoYV9Qq4HQc77QmnTbAxbRK3O53Y7hDHbmwTG6+O2053O3jhBtuNY3c7DAJhjAzRxIyEhJAEQkiq6c33nt1/nPumqlelklQaqnTPWlfvPdVwX73vO3t/e5+9zxGObBhYZWBN2PifM1dlskP95xsrK4HzUXseyDxFcyLkQHySMcbQUJWiIEXQnYh5Bthsxa4tTZu+iVfXlJvfu8qHNRawh3s3OfyfW23g3giA3sXdWTvtCiN6LbACWChiDIACqNafJeNQPmKRBkCq1gKvAGutyv0lM/gI+7cMuK+u9uBeezgf8mEQYLVXBz7be8Fco+YjqN4oxswDQVFQS/0fEGm5jyTAjs8MNB9VYzYYxOAooai1OxH5jjXcXdq3fvdwbI4GAZqzfvbyfLYqtwrmj42YXsWCY6gFMc41JOMoDBtPLIMYIxis2n2ofr3Y5/01PF08VGswXgKYup/JTV9+lYj3VyLmHFUL2BDES2b38bASGoHxRQxgn7Vqbyse2PjT4ZgdKQE8IIKLg9x0+yVj5FPOr0cJ8CcSEcTzBVAbfbnQ598OT9ea2I09sw/i74myvefPy023DxtjPqUaWTSysZpPwD8x1KKPRlY1smL8T+dmRA9mey+Y68Bf7R2uBfCAKD/jgnNBfiLiLVQNwySMO/HDSBHfV41eAb26cGDjs2NZAjkY+Ip52IjMUmfyE/AnDQk836q+KdjfHosEMprgy/aeP8+o/xgiC0jAn5QkQDwf1e0R1d8sH3j2tU7C0HQI9YTFi9NGvR9LAv5klgY+GoUissAj+BFnnpmB1TJ80nudkjw5nf91I8HVic+f9CQwYEORYK5fSfXWyg894DB+Tju4AAd+dvqF13jG+1EC/tQThpG115T61v+kNWPYmqKVWbPOyRXC1GYRcyZqlSSjN1WGRYyo2u3TUvb8PXs2lVz+AI0BXm0AOxT6txnxFqBRlIA/pYZBo8iId9ZAWW5zQnC1qc98A2g+v3yWpsxLgkwDlSTJM/X8AIgqdlCqurRQ2LQ3FgmrDKAamI8a8XrA2gT8qakIwVojfo8G5qOOEKuMm+mzl+fyFfMiInMbq03JmJpaABHUvl5I61L2bCoaQHNVuUKMmRvP/gT8qawFsCrGm5OrmlUtIlCuB1GOoLQoGZPKCijY651fmHVOV74WPI+Yec3qk2RMcTEoqN1ZSOsy01Xz3obInAT8k0kMqiIyp6ti3u5bvJVGPKMaRnGBRzIm5GMWMKYx50ZUaInDwcmuY24ErIjvWQ1X+Iiem1TsTjDoUQSVClQrDmDPhzjgQuM6zzCEVApyudj4HhdPsMwXZalK/d0n44iAr1bQYhHpmoYsOAtZ+i+QxUvgjDPRrjwEARqGaGEQdr+GrluH/OpXEATHmAQiCojq2T4wJ755QoDDGZ4HtSo6UMDMnY//b96H955/hSxcgvakUD9Oumt7flVPAb7RCw89CDN6ndU4ljrASb45vorkEuQPf9brQB/SO4vMB2/Cv/b3YO5MNAStgg6EDm8TAy8SR2AWrAdPPBFX0R+ncEDI+6Kaj1mZ8GDc6RQD1qL9faSuvIbMx29GFs/HFkEPhM7fe4IxHipu5tfbY1RAPA8KEbrlZacDjr0GEFAEcj4iQYLoIYJfq6IK+Vv/nPQN70MjsPtrDljjETfvNKR1/NKtvFmLzXqwdRfs2uUIYI9b/i2VFHwcKvjVKpLJ0v3nXyH4rRXYvhBMPKtpQVo76m6wiqRAX34RBvuhu+dY+/+2kRDgUHx+FILv0/PFvyX4jbcT7asigd8+xcEl1M0wMtQf68TYvPl4zvyEAIdDAC2V6PncV0lf7sA3ge/UfZuAijOt9bbY4RZBDJRBn38WfP845QBajFqC7PhCPR3oJ/ev30/+ve9F91cRz2/MaGl5lDjmM8P+H+uSPyIKew7A9lcgSCUEOPFnvkHLZfwzFtHzR3+CFiPEeC6qq4NOE2xaSNB4HkYYYzD5ADPbgzd2o3vfPCEIkLiA8Zj+aoXu938Cb0YX0UANCbzx+Xzr2CE9PvZAmeiJp7B7thGte/qECboTAhxE9Wu5SHrZcvKrrkSHIsSYRogndIjz6o+Rgi8QGCr/6x6q//A97I5tUK0hQRCvASQicFLM/q7fXY3JB0QDVYzvY7U54YfjTmz9XYLPUvz87VR/dA+S70Jyecgfz1XAhACHFvbVangzTyV3yRVQVkRMQ93XXXcd/HrTndMDCnmP4t/8FZX7v4+ZdRrY6IQBPRGB4ySArZRIL11OcPppUIkQxIk+2xR+rQJQFIgsJusR/vMmyvd+DzNzFoS1IwO/vtroee5qZWBiAY5m4icie87FGB+stYjxmsa+U5Knbv89qPzsflcPkM1zSKWWIs0LHHHCEGo1d6mFdBZy2QnJICYEGG2ogu+TXrAMItzuXBrv0EUHEd/wBR46FBG+8AwE6UOf+fVikrDmXqczMGMGzJ0HixahS5aib18OW3ZgPnsb5PNHZF0SAow2rMVkcvgzZyO1GF/VuJVKscgIEiiKiIcWh9CBA4hnOKRqK1XIdyHnLUcWLYIly2DJUjjzTPSUmWg+JloGyE2HbKalj0cTAky0+ZdMDi83LS6kdmY/NgIjPvJGj53iSis9lyYed7jveWh/H8HHPol3042uniBw+4BpCIQK/fEucRkPTWchk4Vi0emCw5QEiQgcbTKiiOdjgnRT9LUJP2173QAgDPG6Mviz5zozPt5KO43vt3gZUgHpqyD7Q2QwQqrW3UeMy0KKQdLpCVlLSAgwJigWItue9tXRSSAIYi0mJaTf+W40rDUrgw+ScKJSRhachbf8AqSo4AdxfYHbHbTRx1+/v7UTElYmBBjVCwgahlApNWa4dFj4EdV2YoiHDllyv3sNweJz0MKQqwo+SIinxQKp9/0RpjcHtSgWne33NNoSKBSLLiowkhDgqEQAxsOWC0T9+xETJ3dagJDRSIBAGOF15Zh+6xeQVAYtDjpzbUxLmGdiYgi6dw/BtTcQXHcd9Lt0s3QgHApST0Pu2w/FgqtAOgI3kBBg1Ilp0GqF6u5XHW5WR6z6AS0rgC0EEQ8thKSXX0Dvl7+Df8Yi7IF9aGEIrVWhVkMrJbR/P1otk7nx4+T+7D/Hvl6aCadhySaJCSAe8OqrLlw0RwZhEgWMygBQtZRf2ohceU1zFrZa3JZVQJWYBI1iEIMOhaSXv41Tvnkvxf/7I8qPP0j0+k4Ia8i0HvxzLyB11XV4Fy1Hi9blF4yMTC61rjbWr80b3Wpjkgg6WvpPMUGa0ovriQZrGOOjw01tp1XAxu7uTtxpIUSCHF2/fwO5624gGiq4jdWzWejxXUHpQAjGuGJj1YbkU1qCiHoI6nnIQAgb1kM6nUQBRzMCkHSW8o4XKb+8GS/jWr5GisBOEUKLJjAGiSL0QA3KESabx3RNc2nl/hoUQxfWAah0KCxpEYFRhMmCbtiEvvyCI9ERRgIJAQ4aCdToe+iHcTgobSKwExE6kgNBPA8RQcLIXdZlDQXT4ut1pM9vKyuL39P/uQ+q1Qnp5ktcwEGSQfgBhWfXYQdLmEwWq9a1VMRNPho/1k22c9Xu5BRB2usEYlJ1uNEwnx8r/fqiU5yaJudhX9hB9E8/g3zXhCwGJRZgrPjculk/54Ofw+/KQxg1kjIjagFpzQhqW3FofQYbHSuf0CTSyHpDdVcghP/9bujvd2HlBIyEAGOEgVFxkLkf+FNmvGMVtlh1vlpHywq2PG+pFwA6+vXO1cTD3Ys2ikql28c+9AThA/fBtO4JayZJXEAn8D2fsH8fs6/+d5x61Q2E/VW3sjeiB2D0ELItKpAx6gcY2ULW9jyKMFkfu3sflS99Lq5JOPzVv4QA4wF/8ADTL72S+e+/jahQc+INOXgt4KjkGIUEw9Ef/jqyEBiwEaXPfQa761Vk2sS2kiUEaAXfeETFQfJnncvCj/8X18dnAU9cLYBIM8yPBaBpWSJurQscSQj3agRJZBQzUIsg7SOBMPT52wl/+Qgyvde1p03gOAYEEERMS5Kkmd1wJ82dGNvTiBhsrUzQPZPFn7iTINdNWGma/tFmskp7pq5Twai0RBUmJkEnaxHv2uHEZ3dANFhg6M9up/rgA8j0GRMO/lEngIiHtTWqlUGnjOOOGmsjQAhSOYwJUI2ON/qoRiiw+KNfJj9vAbVCBeN7HRJtHaDrmBFsSSnXuUOzoGzEt6oiaiEdID0elafWM3TH5wm3PIf0zDhqHcT+0QS/Uhkgk53OWUt+h9PnX0J22qmAUCi8yRuvreO1LY9SKfeRynSjNjqO+Au14hBLbvwSvRe+g9pQBeONBL8J/UGkoCqq1uX14yNgG/FW645hqnEZmSAZH7Ie4Z4DDH3r25Tu+z4aVpHu6Ue1fVzyMy7Uo2FOK5V+Fi/9l1y24mZmzFqIirOULp/tPoL9e7fy6zX/le3P/4x0pgc9Dp0y4vnUBvYx/6qbWPhvP0V1qAJ+c2cPcPup1jfXtzT3V7UijV0/6pdFkZSPZJ3FthGojVAU65YKUSOo70EApNzRm7WdOyg+9ADFf/wh4a5XMV3djZ1IjurfP9EEqM/8iy7+ECuuuI1IlWpYij8oiT8oRQW8VA7x4MkH/5pNv7ybdLYn1gXHEPyh/Zx6yVWcc9OdhLVq/B6lDdQRV50U8b4/Ns6oWGuRXEB556sMrX+U7DkX4506x4GZMg0i2VCJCv3U3txF5eVnKD+1hsqmp4j69iGZnCv3OkabRkyoCzDGo1weYMmSK1m16jbKlTIqiteyV07rFVVLYITLf+dWjPFY/9g3yORmHBMSiPEIiwN0L7yIZX/4RWwtjE8+Hkd+vcXH11fsNLKYwBANDbHrK7dQfOZJ/Omn4HXPcJXF6SzieaiNsOUS4b492P592GLBaaNsDtMzw834Y7hjyIQSILIhmUw3v3H5zdjQ1azVfWknr2nEYFWplkpc8q5bUIWNa+8inZt+VEkgxmCrJdLTZ3Peh7+Kn8kRVqvtfn/cuZbmHyeeYcfXPkvppQ0Ep85Fa1XCvrcI33rDubc4KSRiwPddEWjPjObmkcdhqxh/Ik1/tdLPWYvfwym9CylXixjT3DdneIxcnz0mNqG1UpnL3n0LCGx47C4yR4sEIk5wiuHcG79M/tR5VIvlRtNn/Q2KDluPH562a9N8Ef60NDv/7g76H/8pfs9MV/kDiB9AkBopGY8j6EeHALjGiflzLnWCN66Y1UbHZPNDpS1xIu5RlGqpzKXvugU4eiQQhFq5wHl/cAezzr2UylC5Ee61nqBl1Wkw1WERgAzL2YQRwfQ0ex64hzd//G387hnuqMXhQJ+gY8IWgxTFGI/urjkxuC11bdD+3LYveLhHFxvXYhJcuPImKsU+148/gaKvWjjAois/wRkrr6U2WMYYb0RhJ621/sPW49sWbMIIvytN/7rH2fXdv8DLTRtZNXSCjwnPA9QBpmV5s+M3dWSRMxPVUplL3+0swcbHJkYTiOdTHdrP3Euu5eyrP+lifWOaYXlrpnK0N9iy/59EFpNPU9y2le3f+DSIidvH7clJALdYEjE49DpGWpYyGecKGk0bK7ST4EjdgRiPWrGf3oWXsPyGv8BWw/qqfvtuXo33UK/0GEUIqiKBT9jfxytfu5lw8ABetuu4JrNOABfgFNOOXevQRi+dNny9jFIM0akoou4+6iQ4EncgxiOqlsj1zuPiD3wF38+6TZvq5V22pdyKzi5AaHVfWqcOW//2MxR3PO9M/yQEH8BLZU/7TxNFAd8L6B94jYXzr6C76zQiW3Mhj44eSo/6GGfZojBk/tkriaKIXVsfw09lxy+qxKA2xHg+l37wW/TMXUJYrjR39Wy19tJuzRR1uqRl7celbi1+PsUr3/0Ce9feRzCtt130nbwEABGfSm2QwaE3OHfJe7EaNQsipPOHPVaeRTAgepgkcOCFlRIX/f4dzDl/JbViye3vN141M7wRwEYE0zLs/Onf89r9dzrwJ+nMPyoEACXws7y573nCqMrSs1ZRiztkG+2NbacVd7g6xO0ohGHIGa0kCLJjZmrEeFSLBzjvPbeyZNX1VItlB74MV6xj3LuFihqFBNMy7F33EFu+81m8TBdT4aSVCSaACwdTfpbtOx/HWsviM1cShrW4V2KcadYRlsIgoo4Ey1YSRZZdWx8dlQTG86kU9rPwsuu58OrPUCuV4xYqacby0iEokc7vQa3Fz2UY3PYCz931cepL22hCgFFJEPhZXtnxKKqw6MwVRFGtxb929v2jhopCvO+acwfOEnQmgRifaqmP0xa9k8uv/xtsZOMbmI6/fkTRhrTqEAe+SQVUB/ax6WsfpjawFy+VPSH2+DthCVCnQSrIsnXHmgYJwjoJZDgJ6lX07VHFcHCkhQTzz16JrZMg1gRiPMJKgWkzF/Cbf3A3fiaPjaL458YhPoYTUzWOPCybv/XHDGzfiJ/tnvR+/xgRILYEQZZXdqzBKixuIUFDGI4CzOjRQbswtNaya8ujBKk8NqriBVlWvf9uumctIKxW4iraMcyLjB7Xqip+NsXz//PzvPnUAwRdvagNmUrjqBKgIQw7kEBaSdDJ93ZU5XUnIk0SLF2Jtcqulx9BxPDO3/sKpy+5jGqx5Fb3aB7X0hAArepeOusO1YhUV4atP/02237+TVJdvVNq5h9DAoxOgjZhKC2G/6CkkEZ0EIUh85etoFopMW/pb7Hs8tVUCi3gM3JfX41DRB0e6TW25otId2XY9eTPef6e/4if654Sgq/jtDoaJWGj5wkMpXIf77zk37Pq8k9SjAtCOFgFTseKnLi6VhQVwQQpLJbI1g5a0VOvTrItBznVn1sb4eUz7N+2iXV3/SEaRfHZAFPzXO1jZAFGtwRRS4g4ruigTcI3d9S0NnSFmDKKYx/LtbQkerx0inLfHn5994epFfvwgsyUBf84EKCdBKqwaMEwYciwMGycaeP61eZChsd6nYhQr/hQi/geNqzx6/92EwO7X8DPdE1Jv3+cCTCMBBYWL+ggDEd1I6ORYWTBdltFj4yShWwxBF4qxfp/+FPeeOb/kcrPmPLgH0cCjE6Cep5gNHV+MDPeabJ36t9rXQZWjUjlMzz3j19ny6PfIZ2fOeXCvROQAGOQYHjaeFzrBzIyezhWoqcuJm1EuivLtid/zKaf/CWpbM/x71Q6eQgwkgSLFqw4tLUDhsf4Y/j8Yb9ObUQql+XNLU/z5Pdvxnipk+4Q9ROAAB1IcFYLCUQOKgQ7uoNOPr+1X89a/HSGwX07Wfu9jxBWC3heMGXj/ROcAIcfHXT28TL6ApPEW8D5HmFYZu3/+BiDe7fip/OTrp5vihGghQSvtpNgPNFB68RvWgjpsOuGq/PyU2l+9cPPsvulh0llp58Uin8SEKBJgm2vjrQE44sORlvorft9SzqfZcMv7uTFJ757Uin+SUKAMUhwyNFB+/eqDcnkc7z01P08/fMvumZUjTiZxwlKgJHuYOFZ7dHBuDdrqnfw2oh0Lsfuret47H/fgvFPPsU/yQjQbgnsGNEBHcRg62trLUEqw8D+HTz4g48S1konpeKfhARokmB7KwmGRQfQSQDWe/wUz/epVQv80w8+xsCB7fipk1PxT1ICdCBBQxhquzAc/lOqiIDnpXj4x59m1/a1pDInr+KfxAQYTgJl0VmuHMzasFl2Xl/YQ1EbYTyfdCbN47/4Ei9s/AHZ3Mmt+Cc5AVpIsOMxioX9nHnGCtKZHCjYlg0YPC8glUkTRTXW/uIveeaf/55MZvpJr/g76uRjWRE0YW9aDJXKALNPPZ+LLvwA8+ZdRiY3E/F9IhtSLO9j584n2fj093jzjc2kM92Jz59KBHAk8KjVilhbY1rX6UzrnksQZKnVSgwM7mJo8HU8E+AHuWTmj0mA6RdUEQkmJwlct08UVbG22tjO1ZgUnpdyaiCZ+WN4VK35KhQF6WkedjOZ3r8D1xjfxfUt6j+Z9QcRU4ioUDCiFKbC36NqG9dUaNo8JhZUtWiA3XFCJfnUTiYL4DDfbVTkxbicMiHASeT8BVDRFwzKs5PM9SdjYhwAqHneN0RrVd0mqcmHctKAb1QjazCPmaEgWo/q7mF7ZSVjSkcARkB3DnWlnjLsfW4I4WERo5DETicB/pGIKPAIO39VMrEkvCdum0zcwNQfxrXUyj3xC6SY8R5Ra3c500CSOpu6w4IRteGuYsZbgxN+qzxef7qo8G1xZ5cnBJi65t+KGFHkm7z+dBFWeXWzr11dF55iA14SpLvZRZ+MqSX+REH7pcbZQ0Mb3ootABZWm6GhDXvV6p0ixiRicKqKP2NUuXNoaMNeWO126W9mBZDZs5dnB6tms4hZgFpNROEU8v1iRNVuK6bscvZsKtE8+qhuHlbLnj2bCqpyc7yDTqIFppLvR0RV/oQ9mwqwupHzadlD7TmF1V5YfvAFP3PqqUaCy9zBZ0mGcJKDH4oEvtXorlLfhq/Cag/ubbj4ERumwGrD4vV+/q38WjH+21XDECQ5Y3jSgu/7asOnCqcUVrDlbSHc27ZeLp0TBdhs7wVzjZq1iCxw+6EnJJhs4COej+o2K3Zlaf/GXTTP7moDu0OyAM/9gL1KVfeK2yctiQwmleL3fIedXhWD79EhyTeaf48Ar3Bg47NC+C5V3S7ie6C15MM94cGvifieqm4Tot8e2r/huRj8jhN4LIEXwWqvcGDz5ojKKtXoKRE/iH9REiGcgEofiET8QNX+OqK6qnBg0zNO9DGq9R5Pts/9gnnzsrnCKXcYMZ8AUKcLPJKM4XFHvm7yAazq14r5vf+BnTtLY838QyEAreIhN335VYj3RSPmfFeAaRMiHEfgwfgiBqt2MxrdXuzb9MBwzA42u8d5MwRWe7Xywy/Wygu+66erJUTON+JNc1/TiOZ5WwkZjs6wsalXMEbEM4p9S1W/UOx760O18svPOZP/HIyzuOcwgGomEnKnXHy61MKPIPIhMd48d9e4R68RNcghHBeVjJYJV5/l8XPxXBOsiT1+tBOVv9PA3F186+nXh2Mz3nG4gLiEUf1mvYu7s1H3u8TY6wTeASwU8eJa89azc5OKs0OCpeWwLdXIAtsUnlBr7it5Aw+yf8tAC/CH1RAhR/5OV3mwptlzffrFuUw5utCg70RlMaJno8xBpEeUHoR0AvCYc7+iQj9oP7BbVV4S4SULvyxnvA1uHb8+VvmwJjqSmfX/AYGjwyRxaT7fAAAAAElFTkSuQmCC';

// Identité du technicien qui prend ou termine une demande.
Future<Map<String, Object?>> signature() async {
  final u = FirebaseAuth.instance.currentUser;
  if (u == null) return {};
  final nom = (await base('users/${u.uid}/nom').get()).value;
  return {'tech': u.uid, 'techNom': '${nom ?? u.email ?? 'Technicien'}'};
}

String corrigePar(DataSnapshot d) =>
    'Corrigé par : ${d.child('techNom').value ?? 'non précisé'}';

class Conseils extends StatelessWidget {
  const Conseils({super.key});

  // Renvoie 'admin', 'tech' ou '' (lecture seulement).
  Future<String> droit() async {
    final uid = monUid();
    if (uid == null) return '';
    try {
      if ((await base('admins/$uid').get()).value == true) return 'admin';
      final p = await base('users/$uid').get();
      return p.child('role').value == 'tech' &&
              p.child('actif').value != false &&
              FirebaseAuth.instance.currentUser?.emailVerified == true
          ? 'tech'
          : '';
    } catch (_) {
      return '';
    }
  }

  Future<void> supprimer(BuildContext context, DataSnapshot f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Supprimer cette fiche ?'),
        content: Text('${f.child('titre').value}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) await f.ref.remove();
  }

  @override
  Widget build(BuildContext context) => Page('Conseils des techniciens', [
        if (!firebaseOk)
          const Text('Service indisponible.')
        else
          FutureBuilder(
            future: droit(),
            builder: (context, d) {
              final role = d.data ?? '';
              return StreamBuilder(
                stream: base('apprendre').onValue,
                builder: (context, snap) {
                  if (snap.hasError) return const Text('Accès refusé.');
                  if (!snap.hasData) return const LinearProgressIndicator();
                  final fiches =
                      snap.data!.snapshot.children.toList().reversed;
                  return Column(children: [
                    if (role.isNotEmpty)
                      FilledButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Ajouter une fiche'),
                        onPressed: () => showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (_) => const FicheConseil()),
                      ),
                    if (fiches.isEmpty)
                      const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('Aucune fiche pour le moment.')),
                    for (final f in fiches)
                      Card(
                        child: ExpansionTile(
                          title: Text('${f.child('titre').value}'),
                          subtitle: Text('Par ${f.child('auteur').value}'),
                          childrenPadding: const EdgeInsets.all(16),
                          children: [
                            SelectableText('${f.child('texte').value}'),
                            if ('${f.child('lien').value ?? ''}'.isNotEmpty)
                              TextButton.icon(
                                icon: const Icon(Icons.open_in_new),
                                label: const Text('Ouvrir le lien'),
                                onPressed: () => launchUrl(Uri.parse(
                                    '${f.child('lien').value}')),
                              ),
                            if (role == 'admin' ||
                                (role == 'tech' &&
                                    f.child('uid').value == monUid()))
                              Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    IconButton(
                                        tooltip: 'Modifier',
                                        icon: const Icon(Icons.edit),
                                        onPressed: () => showDialog(
                                            context: context,
                                            barrierDismissible: false,
                                            builder: (_) => FicheConseil(f))),
                                    IconButton(
                                        tooltip: 'Supprimer',
                                        icon: const Icon(Icons.delete),
                                        onPressed: () => supprimer(context, f)),
                                  ]),
                          ],
                        ),
                      ),
                  ]);
                },
              );
            },
          ),
      ]);
}

class FicheConseil extends StatefulWidget {
  final DataSnapshot? f;
  const FicheConseil([this.f, Key? key]) : super(key: key);
  @override
  State<FicheConseil> createState() => _FicheConseilState();
}

class _FicheConseilState extends State<FicheConseil> {
  late final titre =
      TextEditingController(text: '${widget.f?.child('titre').value ?? ''}');
  late final texte =
      TextEditingController(text: '${widget.f?.child('texte').value ?? ''}');
  late final lien =
      TextEditingController(text: '${widget.f?.child('lien').value ?? ''}');
  String erreur = '';
  bool enCours = false;

  @override
  void dispose() {
    titre.dispose();
    texte.dispose();
    lien.dispose();
    super.dispose();
  }

  Future<void> publier() async {
    final l = lien.text.trim();
    if (titre.text.trim().isEmpty || texte.text.trim().isEmpty) {
      setState(() => erreur = 'Écris un titre et des explications.');
      return;
    }
    if (l.isNotEmpty && !l.startsWith('https://')) {
      setState(() => erreur = 'Le lien doit commencer par https://');
      return;
    }
    setState(() => enCours = true);
    try {
      final valeurs = <String, Object?>{
        'titre': titre.text.trim(),
        'texte': texte.text.trim(),
        'lien': l,
      };
      final f = widget.f;
      if (f == null) {
        final moi = await signature();
        await base('apprendre').push().set({
          ...valeurs,
          'uid': moi['tech'],
          'auteur': moi['techNom'],
        });
      } else {
        await f.ref.update(valeurs);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          enCours = false;
          erreur =
              'La publication a échoué. Vérifie les règles Firebase. ($e)';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.f == null ? 'Nouvelle fiche' : 'Modifier la fiche'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: titre,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Titre')),
            TextField(
                controller: texte,
                maxLength: 4000,
                minLines: 5,
                maxLines: 12,
                decoration: const InputDecoration(
                    labelText: 'Explications, étape par étape')),
            TextField(
                controller: lien,
                decoration: const InputDecoration(
                    labelText: 'Lien (facultatif)', hintText: 'https://')),
            Text(erreur),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: enCours ? null : publier,
              child: const Text('Publier')),
        ],
      );
}

final bloque = ValueNotifier<bool>(false);

Future<void> noterConnexion(String uid) async {
  try {
    // Seulement si le profil existe déjà.
    if ((await base('users/$uid/role').get()).exists) {
      await base('users/$uid/derniere').set(ServerValue.timestamp);
    }
  } catch (_) {}
}

class EcranBloque extends StatelessWidget {
  const EcranBloque({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.block, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              const Text(
                  'L’accès à ton compte est bloqué.\nÉcris à $courriel pour en savoir plus.',
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                  await FirebaseAuth.instance.signInAnonymously();
                },
                child: const Text('Se déconnecter'),
              ),
            ]),
          ),
        ),
      );
}

void ecrireAuClient(BuildContext context, String uid) =>
    aller(context, Clavardage(uid, technicien: true));

class MesMessages extends StatelessWidget {
  const MesMessages({super.key});
  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid == null) return const SizedBox.shrink();
        return StreamBuilder(
          key: ValueKey(uid),
          stream: base('chats/$uid').onValue,
          builder: (context, snap) {
            final chat = snap.data?.snapshot;
            if (chat == null) return const SizedBox.shrink();
            final lu = chat.child('lu').value;
            var recus = 0, nouveaux = 0;
            for (final m in chat.child('messages').children) {
              if (m.child('de').value != 'tech') continue;
              recus++;
              final date = m.child('date').value;
              if (date is int && date > (lu is int ? lu : 0)) nouveaux++;
            }
            if (recus == 0) return const SizedBox.shrink();
            return Card(
              color: nouveaux > 0
                  ? Theme.of(context).colorScheme.primaryContainer
                  : null,
              child: ListTile(
                leading: Badge(
                  isLabelVisible: nouveaux > 0,
                  label: Text('$nouveaux'),
                  child: const Icon(Icons.mail, size: 32),
                ),
                title: Text(nouveaux == 0
                    ? 'Mes messages'
                    : nouveaux == 1
                        ? 'Nouveau message d’un technicien'
                        : '$nouveaux nouveaux messages d’un technicien'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => aller(context, Clavardage(uid)),
              ),
            );
          },
        );
      },
    );
  }
}

class MonDossier extends StatefulWidget {
  const MonDossier({super.key});
  @override
  State<MonDossier> createState() => _MonDossierState();
}

class _MonDossierState extends State<MonDossier> {
  final nom = TextEditingController();
  final telephone = TextEditingController();
  late final email = TextEditingController(
      text: FirebaseAuth.instance.currentUser?.email ?? '');
  final uid = FirebaseAuth.instance.currentUser!.uid;
  late final flux = base('demandes/$uid').onValue;
  String message = '';

  @override
  void initState() {
    super.initState();
    charger();
  }

  Future<void> charger() async {
    try {
      final p = await base('users/$uid').get();
      // Après un changement de courriel validé, on met le profil à jour.
      final actuel = FirebaseAuth.instance.currentUser?.email;
      if (p.exists && actuel != null && p.child('email').value != actuel) {
        await base('users/$uid/email').set(actuel);
      }
      if (!mounted) return;
      nom.text = '${p.child('nom').value ?? ''}';
      telephone.text = '${p.child('telephone').value ?? ''}';
    } catch (_) {
      if (mounted) setState(() => message = 'Profil impossible à charger.');
    }
  }

  @override
  void dispose() {
    nom.dispose();
    telephone.dispose();
    email.dispose();
    super.dispose();
  }

  Future<void> enregistrerProfil() async {
    final u = FirebaseAuth.instance.currentUser!;
    final n = nom.text.trim(), c = email.text.trim();
    if (n.isEmpty || !c.contains('@')) {
      setState(() => message = 'Écris ton nom et un courriel valide.');
      return;
    }
    try {
      await base('users/$uid')
          .update({'nom': n, 'telephone': telephone.text.trim()});
      var texte = 'Modifications enregistrées ✔';
      if (c != u.email) {
        await u.verifyBeforeUpdateEmail(c);
        texte = 'Un lien a été envoyé à $c. Clique dessus pour confirmer, '
            'puis reconnecte-toi avec le nouveau courriel.';
      }
      if (mounted) setState(() => message = texte);
    } catch (e) {
      final code = e is FirebaseException ? e.code : '$e';
      if (mounted) {
        setState(() => message = code == 'requires-recent-login'
            ? 'Pour changer le courriel, déconnecte-toi, reconnecte-toi et recommence.'
            : code == 'email-already-in-use'
                ? 'Ce courriel est déjà utilisé.'
                : 'L’enregistrement a échoué. Code : $code');
      }
    }
  }

  Future<void> motDePasse() async {
    try {
      final c = FirebaseAuth.instance.currentUser!.email!;
      await FirebaseAuth.instance.sendPasswordResetEmail(email: c);
      if (mounted) {
        setState(() => message = 'Courriel envoyé à $c pour changer le mot de passe.');
      }
    } catch (_) {
      if (mounted) setState(() => message = 'Courriel non envoyé.');
    }
  }

  String quand(Object? v) {
    if (v is! int) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(v);
    String n(int x) => x.toString().padLeft(2, '0');
    return '${d.year}-${n(d.month)}-${n(d.day)} à ${d.hour} h ${n(d.minute)}';
  }

  Widget etape(String titre, bool faite, [String detail = '']) => ListTile(
        dense: true,
        leading: Icon(
            faite ? Icons.check_circle : Icons.radio_button_unchecked,
            color: faite ? Colors.green : Colors.grey),
        title: Text(titre),
        subtitle: detail.isEmpty ? null : Text(detail),
      );

  Widget demande(DataSnapshot d) {
    String lire(String cle) => '${d.child(cle).value ?? ''}';
    final statut = lire('statut');
    final fini = statut == 'Terminée';
    return Card(
      child: ExpansionTile(
        leading: Icon(fini ? Icons.task_alt : Icons.pending_actions,
            color: fini ? Colors.green : Colors.orange),
        title: Text('${numeroTicket(d.key!)} · ${lire('service')}'),
        subtitle: Text('${fini ? 'Corrigé' : statut} · ${lire('date')}'),
        childrenPadding: const EdgeInsets.all(12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Problème : ${lire('description')}'),
          Text('Contact : ${lire('moyen')} ${lire('contact')}'),
          Text('Type : ${lire('type')}'),
          const SizedBox(height: 8),
          const Text('Suivi', style: TextStyle(fontWeight: FontWeight.bold)),
          etape('Demande reçue', true, lire('date')),
          etape('Prise en charge par un technicien', statut != 'Reçue',
              quand(d.child('dateEnCours').value)),
          etape('Problème corrigé', fini, quand(d.child('dateFin').value)),
          if (fini && lire('solution').isNotEmpty)
            Text('Solution : ${lire('solution')}'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Page('Mon compte', [
        grille([
          Tuile('Mes appareils', Icons.devices, page: Appareils(uid)),
          const Tuile('C’est quoi mon ordi ?', Icons.computer, page: MonOrdi()),
          const Tuile('Mes rendez-vous', Icons.event, page: RendezVous()),
          Tuile('Mes tests de vitesse', Icons.network_check,
              page: TestsVitesse(uid)),
          const Tuile('Rappels d’entretien', Icons.build_circle,
              page: Rappels()),
          Tuile('Mes factures', Icons.payments, page: MesFactures(uid)),
          Tuile('Rapports et soumissions', Icons.receipt_long,
              page: Documents(uid)),
          const Tuile('Bilan de santé', Icons.health_and_safety, page: Bilan()),
        ]),
        const Divider(height: 32),
        TextField(
            controller: nom,
            decoration: const InputDecoration(labelText: 'Nom')),
        TextField(
            controller: telephone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Téléphone')),
        TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Courriel')),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: enregistrerProfil,
            child: const Text('Enregistrer les modifications')),
        TextButton(
            onPressed: motDePasse,
            child: const Text('Changer mon mot de passe')),
        if (message.isNotEmpty) Card(child: ListTile(title: Text(message))),
        const Divider(height: 32),
        const AlerteSatisfaction(),
        const CarteCredits(),
        const Divider(height: 32),
        const Text('Mes demandes',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        StreamBuilder(
          stream: flux,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste =
                snap.data!.snapshot.children.toList().reversed.toList();
            if (liste.isEmpty) {
              return const Text('Aucune demande avec ce compte.');
            }
            final corriges = liste
                .where((d) => d.child('statut').value == 'Terminée')
                .length;
            return Column(children: [
              Text('En cours : ${liste.length - corriges} · Corrigées : $corriges'),
              for (final d in liste) demande(d),
            ]);
          },
        ),
        const Divider(height: 32),
        option(context, Icons.engineering, 'Devenir technicien',
            const Devenir()),
        option(context, Icons.share, 'Recommander l’application à un ami',
            const Partager()),
        const Divider(height: 32),
        const SupprimerCompte(),
      ]);
}

String nomDuChat(DataSnapshot c) {
  var nom = 'Visiteur';
  for (final m in c.child('messages').children) {
    final n = m.child('nom').value;
    if (n != null) nom = '$n';
  }
  return nom;
}

Future<bool> estEquipe() async {
  final uid = monUid();
  if (uid == null) return false;
  try {
    if ((await base('admins/$uid').get()).value == true) return true;
    final p = await base('users/$uid').get();
    return p.child('role').value == 'tech' &&
        p.child('actif').value != false &&
        FirebaseAuth.instance.currentUser?.emailVerified == true;
  } catch (_) {
    return false;
  }
}

class BoutonChat extends StatefulWidget {
  const BoutonChat({super.key});
  @override
  State<BoutonChat> createState() => _BoutonChatState();
}

class _BoutonChatState extends State<BoutonChat> {
  Future<void> ouvrir(bool equipe) async {
    if (equipe) {
      aller(context, const Conversations());
      return;
    }
    try {
      final auth = FirebaseAuth.instance;
      final uid = auth.currentUser?.uid ??
          (await auth.signInAnonymously()).user!.uid;
      if (mounted) aller(context, Clavardage(uid));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Clavardage indisponible pour le moment.')));
      }
    }
  }

  // Équipe : conversations en attente. Client : messages non lus.
  int compter(DataSnapshot? d, bool equipe) {
    if (d == null) return 0;
    var n = 0;
    if (equipe) {
      for (final c in d.children) {
        final m = c.child('messages').children;
        if (m.isNotEmpty && m.last.child('de').value == 'client') n++;
      }
    } else {
      final lu = d.child('lu').value;
      for (final m in d.child('messages').children) {
        final date = m.child('date').value;
        if (m.child('de').value == 'tech' &&
            date is int &&
            date > (lu is int ? lu : 0)) {
          n++;
        }
      }
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        return FutureBuilder(
          key: ValueKey(uid),
          future: estEquipe(),
          builder: (context, e) {
            final equipe = e.data == true;
            final bouton = StreamBuilder(
              key: ValueKey('$uid $equipe'),
              stream: uid == null
                  ? null
                  : base(equipe ? 'chats' : 'chats/$uid').onValue,
              builder: (context, snap) {
                final n = compter(snap.data?.snapshot, equipe);
                return FloatingActionButton.extended(
                  heroTag: null,
                  onPressed: () => ouvrir(equipe),
                  icon: Badge(
                    isLabelVisible: n > 0,
                    label: Text('$n'),
                    child: const Icon(Icons.chat),
                  ),
                  label: const Text('Chat'),
                );
              },
            );
            return equipe ? bouton : SiTech(child: bouton);
          },
        );
      },
    );
  }
}

class DonnerAvis extends StatefulWidget {
  const DonnerAvis({super.key});
  @override
  State<DonnerAvis> createState() => _DonnerAvisState();
}

class _DonnerAvisState extends State<DonnerAvis> {
  final nom = TextEditingController();
  final contact = TextEditingController();
  final aime = TextEditingController();
  final bloque_ = TextEditingController();
  int note = 0;
  bool enCours = false, envoye = false;
  String erreur = '';

  @override
  void dispose() {
    nom.dispose();
    contact.dispose();
    aime.dispose();
    bloque_.dispose();
    super.dispose();
  }

  Future<void> envoyer() async {
    if (note == 0) {
      setState(() => erreur = 'Choisis une note de 1 à 5 étoiles.');
      return;
    }
    setState(() {
      enCours = true;
      erreur = '';
    });
    try {
      if (!firebaseOk) throw 'hors service';
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) await auth.signInAnonymously();
      await base('avis').push().set({
        'note': note,
        'nom': nom.text.trim(),
        'contact': contact.text.trim(),
        'aime': aime.text.trim(),
        'bloque': bloque_.text.trim(),
        'date': ServerValue.timestamp,
        'lu': false,
      });
      if (mounted) setState(() => envoye = true);
    } catch (_) {
      if (mounted) {
        setState(() {
          enCours = false;
          erreur = 'Ton avis n’a pas été envoyé. Réessaie plus tard.';
        });
      }
    }
  }

  Widget champ(TextEditingController c, String titre,
          {int lignes = 1, int max = 100}) =>
      TextField(
          controller: c,
          maxLines: lignes,
          maxLength: max,
          decoration: InputDecoration(labelText: titre));

  @override
  Widget build(BuildContext context) => Page('Donner mon avis', [
        if (envoye)
          const Card(
              child: ListTile(
                  leading: Icon(Icons.check_circle, color: Colors.green),
                  title: Text('Merci ! Ton avis a été envoyé.')))
        else ...[
          const Text('Ta note'),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 36,
                tooltip: '$i sur 5',
                icon: Icon(i <= note ? Icons.star : Icons.star_border,
                    color: Colors.amber),
                onPressed: () => setState(() => note = i),
              ),
          ]),
          champ(aime, 'Ce que tu as aimé', lignes: 3, max: 1000),
          champ(bloque_, 'Ce qui t’a bloqué', lignes: 3, max: 1000),
          champ(nom, 'Ton nom (facultatif)'),
          champ(contact, 'Courriel ou téléphone (facultatif)'),
          const Text('N’écris aucun mot de passe.'),
          if (erreur.isNotEmpty) Text(erreur),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: enCours ? null : envoyer,
              child: const Text('Envoyer mon avis')),
        ],
      ]);
}

// Admin ou co-admin : seuls à pouvoir lire les avis.
Future<bool> litLesAvis() async {
  final uid = monUid();
  if (uid == null) return false;
  try {
    if ((await base('admins/$uid').get()).value == true) return true;
  } catch (_) {}
  try {
    return (await base('coadmins/$uid').get()).value == true &&
        FirebaseAuth.instance.currentUser?.emailVerified == true;
  } catch (_) {
    return false;
  }
}

class AlerteAvis extends StatelessWidget {
  const AlerteAvis({super.key});
  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) => FutureBuilder(
        key: ValueKey(FirebaseAuth.instance.currentUser?.uid),
        future: litLesAvis(),
        builder: (context, droit) {
          if (droit.data != true) return const SizedBox.shrink();
          int nonLus(DataSnapshot? d) => (d?.children ?? const <DataSnapshot>[])
              .where((a) => a.child('lu').value != true)
              .length;
          return StreamBuilder(
            stream: base('avis').onValue,
            builder: (context, avis) => StreamBuilder(
              stream: base('propositions').onValue,
              builder: (context, idees) {
              final n = nonLus(avis.data?.snapshot) +
                  nonLus(idees.data?.snapshot);
              return Card(
                child: ListTile(
                  leading: Badge(
                    isLabelVisible: n > 0,
                    label: Text('$n'),
                    child: const Icon(Icons.rate_review, size: 32),
                  ),
                  title: const Text('Mes messages : avis et propositions'),
                  subtitle: Text(n == 0 ? 'Rien de nouveau' : '$n non lu(s)'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => aller(context, const AvisRecus()),
                ),
              );
              },
            ),
          );
        },
      ),
    );
  }
}

class AvisRecus extends StatelessWidget {
  const AvisRecus({super.key});

  String quand(Object? v) {
    if (v is! int) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(v);
    String n(int x) => x.toString().padLeft(2, '0');
    return '${d.year}-${n(d.month)}-${n(d.day)} à ${d.hour} h ${n(d.minute)}';
  }

  @override
  Widget build(BuildContext context) => Page('Mes messages', [
        StreamBuilder(
          stream: base('avis').onValue,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste =
                snap.data!.snapshot.children.toList().reversed.toList();
            if (liste.isEmpty) return const Text('Aucun avis pour le moment.');
            return Column(children: [
              for (final a in liste)
                Card(
                  key: ValueKey(a.key),
                  child: ExpansionTile(
                    leading: Icon(
                        a.child('lu').value == true
                            ? Icons.drafts
                            : Icons.mark_email_unread,
                        color: a.child('lu').value == true
                            ? Colors.grey
                            : Colors.amber),
                    title: Text(
                        '${'★' * ((a.child('note').value as int?) ?? 0)}  '
                        '${'${a.child('nom').value ?? ''}'.isEmpty ? 'Anonyme' : a.child('nom').value}'),
                    subtitle: Text(quand(a.child('date').value)),
                    onExpansionChanged: (ouvert) {
                      if (ouvert && a.child('lu').value != true) {
                        a.ref.update({'lu': true}).catchError((_) {});
                      }
                    },
                    childrenPadding: const EdgeInsets.all(12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText('Aimé : ${a.child('aime').value ?? ''}\n\n'
                          'Bloqué : ${a.child('bloque').value ?? ''}\n\n'
                          'Contact : ${a.child('contact').value ?? ''}'),
                    ],
                  ),
                ),
            ]);
          },
        ),
        const Divider(height: 32),
        const Text('Propositions de contenu',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        StreamBuilder(
          stream: base('propositions').onValue,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste =
                snap.data!.snapshot.children.toList().reversed.toList();
            if (liste.isEmpty) return const Text('Aucune proposition.');
            return Column(children: [
              for (final p in liste)
                Card(
                  key: ValueKey(p.key),
                  child: ExpansionTile(
                    leading: Icon(
                        p.child('lu').value == true
                            ? Icons.drafts
                            : Icons.lightbulb,
                        color: p.child('lu').value == true
                            ? Colors.grey
                            : Colors.amber),
                    title: Text('${p.child('titre').value}'),
                    subtitle: Text(
                        '${p.child('categorie').value} · ${quand(p.child('date').value)}'),
                    onExpansionChanged: (ouvert) {
                      if (ouvert && p.child('lu').value != true) {
                        p.ref.update({'lu': true}).catchError((_) {});
                      }
                    },
                    childrenPadding: const EdgeInsets.all(12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText('${p.child('texte').value}\n\n'
                          'Nom : ${p.child('nom').value ?? ''}\n'
                          'Contact : ${p.child('contact').value ?? ''}'),
                    ],
                  ),
                ),
            ]);
          },
        ),
      ]);
}

class InterrupteurCoAdmin extends StatelessWidget {
  final String uid;
  const InterrupteurCoAdmin(this.uid, {super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: base('coadmins/$uid').onValue,
        builder: (context, snap) => SwitchListTile(
          title: const Text('Co-admin'),
          subtitle: const Text('Peut lire les avis'),
          value: snap.data?.snapshot.value == true,
          onChanged: (v) async {
            try {
              await base('coadmins/$uid').set(v ? true : null);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('La modification a échoué : $e')));
              }
            }
          },
        ),
      );
}

class ProposerContenu extends StatefulWidget {
  const ProposerContenu({super.key});
  @override
  State<ProposerContenu> createState() => _ProposerContenuState();
}

class _ProposerContenuState extends State<ProposerContenu> {
  static const categories = [
    'Un problème à ajouter',
    'Un truc ou une astuce',
    'Une formation',
    'Autre',
  ];
  final titre = TextEditingController();
  final texte = TextEditingController();
  final nom = TextEditingController();
  final contact = TextEditingController();
  String categorie = categories.first;
  bool enCours = false, envoye = false;
  String erreur = '';

  @override
  void dispose() {
    titre.dispose();
    texte.dispose();
    nom.dispose();
    contact.dispose();
    super.dispose();
  }

  Future<void> envoyer() async {
    if (titre.text.trim().isEmpty || texte.text.trim().isEmpty) {
      setState(() => erreur = 'Écris un titre et une description.');
      return;
    }
    setState(() {
      enCours = true;
      erreur = '';
    });
    try {
      if (!firebaseOk) throw 'hors service';
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) await auth.signInAnonymously();
      await base('propositions').push().set({
        'categorie': categorie,
        'titre': titre.text.trim(),
        'texte': texte.text.trim(),
        'nom': nom.text.trim(),
        'contact': contact.text.trim(),
        'date': ServerValue.timestamp,
        'lu': false,
      });
      if (mounted) setState(() => envoye = true);
    } catch (_) {
      if (mounted) {
        setState(() {
          enCours = false;
          erreur = 'Ta proposition n’a pas été envoyée. Réessaie plus tard.';
        });
      }
    }
  }

  Widget champ(TextEditingController c, String libelle,
          {int lignes = 1, int max = 100}) =>
      TextField(
          controller: c,
          maxLines: lignes,
          maxLength: max,
          decoration: InputDecoration(labelText: libelle));

  @override
  Widget build(BuildContext context) => Page('Proposer du contenu', [
        if (envoye)
          const Card(
              child: ListTile(
                  leading: Icon(Icons.check_circle, color: Colors.green),
                  title: Text('Merci ! Ta proposition a été envoyée.')))
        else ...[
          const Text('Qu’aimerais-tu voir dans l’application ?'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in categories)
              ChoiceChip(
                  label: Text(c),
                  selected: categorie == c,
                  onSelected: (_) => setState(() => categorie = c)),
          ]),
          champ(titre, 'Titre'),
          champ(texte, 'Description', lignes: 5, max: 2000),
          champ(nom, 'Ton nom (facultatif)'),
          champ(contact, 'Courriel ou téléphone (facultatif)'),
          const Text('N’écris aucun mot de passe.'),
          if (erreur.isNotEmpty) Text(erreur),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: enCours ? null : envoyer,
              child: const Text('Envoyer ma proposition')),
        ],
      ]);
}

class ChoixForfait extends StatefulWidget {
  const ChoixForfait({super.key});
  @override
  State<ChoixForfait> createState() => _ChoixForfaitState();
}

class _ChoixForfaitState extends State<ChoixForfait> {
  int? appareils, video, travail, jeux;

  // Chaque réponse porte un nombre de Mb/s (estimation généreuse).
  Widget question(String titre, Map<String, int> choix, int? valeur,
          void Function(int) choisir) =>
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titre, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in choix.entries)
              ChoiceChip(
                  label: Text(c.key),
                  selected: valeur == c.value,
                  onSelected: (_) => setState(() => choisir(c.value))),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final complet =
        appareils != null && video != null && travail != null && jeux != null;
    final total = complet ? appareils! + video! + travail! + jeux! : 0;
    final vitesse = total <= 60
        ? 50
        : total <= 160
            ? 100
            : total <= 320
                ? 300
                : 500;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Divider(height: 32),
      const Text('Quelle vitesse te faut-il ?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      question(
          'Combien d’appareils sont connectés à Internet ?',
          const {'1 à 5': 25, '6 à 10': 50, '11 à 20': 100, '21 et plus': 150},
          appareils,
          (v) => appareils = v),
      question(
          'Netflix ou autre : combien d’écrans en même temps ?',
          const {'Aucun': 0, '1': 25, '2 ou 3': 75, '4 et plus': 125},
          video,
          (v) => video = v),
      question(
          'Fais-tu du télétravail ?',
          const {'Non': 0, 'Une personne': 50, '2 personnes ou plus': 100},
          travail,
          (v) => travail = v),
      question('Quelqu’un joue-t-il à des jeux vidéo en ligne ?',
          const {'Non': 0, 'Oui': 50}, jeux, (v) => jeux = v),
      const SizedBox(height: 16),
      if (!complet)
        const Text('Réponds aux 4 questions pour voir la suggestion.')
      else
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: ListTile(
            leading: const Icon(Icons.speed, size: 36),
            title: Text('Forfait suggéré : environ $vitesse Mb/s',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text([
              'C’est une estimation.',
              if (travail! > 0)
                'Télétravail : vérifie aussi la vitesse d’envoi (au moins 10 Mb/s).',
              if (jeux! > 0)
                'Jeux : branche la console ou l’ordinateur par câble si possible.',
              'Vérifie aussi la limite de données et le prix après la promotion.',
            ].join('\n')),
          ),
        ),
    ]);
  }
}

class Routeur extends StatefulWidget {
  const Routeur({super.key});
  @override
  State<Routeur> createState() => _RouteurState();
}

class _RouteurState extends State<Routeur> {
  int? forfait;
  bool? grand;

  // Vitesse du forfait : (routeur conseillé, ports, explication).
  static const conseils = <int, (String, String, String)>{
    100: (
      'Wi-Fi 5 (AC1200) ou Wi-Fi 6 (AX1800)',
      'Ports 1 Gb/s de préférence',
      'Un vieux port 100 Mb/s donne environ 95 Mb/s au maximum.'
    ),
    300: (
      'Wi-Fi 6 (AX1800)',
      'Ports 1 Gb/s',
      'Un port limité à 100 Mb/s ferait perdre les deux tiers de ta vitesse.'
    ),
    500: (
      'Wi-Fi 6 (AX3000)',
      'Ports 1 Gb/s',
      'Évite les vieux routeurs qui ne suivent pas cette vitesse.'
    ),
    1000: (
      'Wi-Fi 6 ou 6E (AX3000 ou plus)',
      'Port Internet 1 Gb/s au minimum, 2,5 Gb/s idéalement',
      'Un routeur limité à 500 Mb/s coupe ton forfait de moitié. Un port 1 Gb/s plafonne vers 940 Mb/s.'
    ),
    1500: (
      'Wi-Fi 6E ou Wi-Fi 7',
      'Port Internet et au moins un port réseau 2,5 Gb/s',
      'Avec des ports 1 Gb/s, tu ne dépasseras pas environ 940 Mb/s par appareil branché.'
    ),
  };

  Widget puce<T>(String texte, T valeur, T? choisi, void Function(T) choisir) =>
      ChoiceChip(
          label: Text(texte),
          selected: choisi == valeur,
          onSelected: (_) => setState(() => choisir(valeur)));

  @override
  Widget build(BuildContext context) {
    final c = conseils[forfait];
    const gras = TextStyle(fontWeight: FontWeight.bold);
    return Page('Choisir son routeur', [
      const Text(
          'Ton routeur peut limiter ta vitesse. Exemple : un routeur limité à 500 Mb/s avec un forfait 1 Gb/s ne donnera jamais plus de 500 Mb/s.'),
      const SizedBox(height: 16),
      const Text('Quelle est la vitesse de ton forfait ?', style: gras),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final v in const {
          '100 Mb/s ou moins': 100,
          'Environ 300 Mb/s': 300,
          'Environ 500 Mb/s': 500,
          'Environ 1 Gb/s': 1000,
          '1,5 Gb/s ou plus': 1500,
        }.entries)
          puce<int>(v.key, v.value, forfait, (x) => forfait = x),
      ]),
      const SizedBox(height: 16),
      const Text('Ta maison est-elle grande ou sur plusieurs étages ?',
          style: gras),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        puce<bool>('Non', false, grand, (x) => grand = x),
        puce<bool>('Oui', true, grand, (x) => grand = x),
      ]),
      const SizedBox(height: 16),
      if (c != null)
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: ListTile(
            leading: const Icon(Icons.router, size: 36),
            title: Text(c.$1, style: gras),
            subtitle: Text('${c.$2}.\n${c.$3}'
                '${grand == true ? '\n\nGrande maison : choisis un système Wi-Fi maillé (« mesh ») qui respecte aussi ces vitesses.' : ''}'),
          ),
        ),
      const Card(
        child: ExpansionTile(
          title: Text('À vérifier aussi'),
          childrenPadding: EdgeInsets.all(16),
          children: [
            Text('• Sur la boîte ou la fiche du routeur, cherche la vitesse du port « WAN » ou « Internet ».\n'
                '• Les gros chiffres (AX3000, etc.) additionnent les bandes Wi-Fi : un appareil n’atteint pas ce total.\n'
                '• Câble réseau : catégorie 5e au minimum, 6 de préférence.\n'
                '• Un vieux téléphone ou ordinateur peut aussi limiter la vitesse.\n'
                '• Modem-routeur du fournisseur : si tu ajoutes ton routeur, demande le mode pont (« bridge »).\n'
                '• Teste avec un câble pour savoir si le problème vient du Wi-Fi.'),
          ],
        ),
      ),
      option(context, Icons.network_check, 'Tester ma vitesse',
          const TestVitesse()),
    ]);
  }
}

class Donnees extends StatelessWidget {
  const Donnees({super.key});

  static const fiches = <(IconData, String, String)>[
    (
      Icons.verified_user,
      'La règle à retenir : 3-2-1',
      '• 3 copies de tes fichiers (l’original et 2 sauvegardes).\n'
          '• Sur 2 supports différents (ex. disque externe et nuage).\n'
          '• Dont 1 ailleurs que chez toi (le nuage, ou un disque laissé chez un proche).'
    ),
    (
      Icons.checklist,
      'Quoi sauvegarder et quand',
      '• Photos, vidéos, documents, factures, documents d’impôts.\n'
          '• Contacts et photos du cellulaire.\n'
          '• Favoris, mots de passe (dans un gestionnaire) et codes de secours.\n'
          '• Au moins une fois par semaine, ou automatiquement.\n'
          'Les programmes se réinstallent : ce sont tes fichiers personnels qui sont irremplaçables.'
    ),
    (
      Icons.save,
      'Disque dur externe : Windows',
      'Choisis un disque au moins 2 fois plus grand que tes fichiers.\n\n'
          'Copie simple :\n'
          '1. Branche le disque.\n'
          '2. Ouvre l’Explorateur de fichiers (touche Windows + E).\n'
          '3. Copie les dossiers Documents, Images, Bureau et Vidéos sur le disque, dans un dossier daté.\n\n'
          'Automatique (Historique des fichiers) :\n'
          '1. Dans la recherche Windows, écris « Historique des fichiers ».\n'
          '2. Choisis le disque, puis Activer.'
    ),
    (
      Icons.laptop_mac,
      'Disque dur externe : Mac',
      '1. Branche le disque.\n'
          '2. Réglages Système, Général, Time Machine.\n'
          '3. Ajoute le disque de sauvegarde.\n'
          'Le disque peut être effacé pendant la préparation : utilise un disque vide.'
    ),
    (
      Icons.usb,
      'Clé USB',
      'Pratique pour copier ou transporter quelques fichiers importants.\n\n'
          '1. Branche la clé.\n'
          '2. Sélectionne tes fichiers, puis Ctrl + C.\n'
          '3. Ouvre la clé et fais Ctrl + V.\n'
          '4. Ouvre quelques fichiers sur la clé pour vérifier.\n'
          '5. Éjecte la clé avant de la retirer.\n\n'
          'Une clé se perd et peut lâcher : elle ne doit jamais être ta seule copie.'
    ),
    (
      Icons.cloud,
      'Nuage : quelle option ?',
      'Espace gratuit (peut changer) :\n'
          '• OneDrive (Windows) : 5 Go.\n'
          '• Google Drive : jusqu’à 15 Go, partagés avec Gmail et Photos. Certains nouveaux comptes sans numéro de téléphone n’ont que 5 Go.\n'
          '• iCloud (iPhone, Mac) : 5 Go.\n'
          '• Dropbox : 2 Go.\n'
          'Des forfaits payants offrent plus d’espace.'
    ),
    (
      Icons.cloud_upload,
      'Nuage : comment faire',
      'Ordinateur :\n'
          '1. Ouvre OneDrive (déjà dans Windows), Google Drive, iCloud ou Dropbox et connecte-toi.\n'
          '2. Choisis les dossiers à synchroniser.\n'
          '3. Attends que la synchronisation soit terminée.\n\n'
          'Cellulaire :\n'
          '• Android : Google Photos, puis active la sauvegarde.\n'
          '• iPhone : Réglages, ton nom, iCloud, puis Photos et Sauvegarde iCloud.\n\n'
          'Attention : la synchronisation n’est pas une sauvegarde complète. Un fichier supprimé l’est souvent partout. Garde aussi une copie sur un disque.'
    ),
    (
      Icons.lock,
      'Protéger contre les virus et les rançongiciels',
      '• Débranche le disque externe après la sauvegarde.\n'
          '• Mot de passe unique et double vérification sur ton compte nuage.\n'
          '• Fais les mises à jour.\n'
          '• Teste de temps en temps : ouvre quelques fichiers sauvegardés.'
    ),
    (
      Icons.warning,
      'Disque qui fait du bruit ou fichiers perdus',
      'Arrête d’utiliser l’appareil : continuer peut rendre la récupération impossible. N’installe rien sur le disque touché et demande un technicien.'
    ),
  ];

  @override
  Widget build(BuildContext context) => Page('Protéger vos données', [
        for (final f in fiches)
          Card(
            child: ExpansionTile(
              leading: Icon(f.$1),
              title: Text(f.$2),
              expandedAlignment: Alignment.centerLeft,
              childrenPadding: const EdgeInsets.all(16),
              children: [Text(f.$3)],
            ),
          ),
        option(context, Icons.support_agent,
            'Besoin d’aide pour tes sauvegardes ?',
            const Contact('Sauvegarde de données')),
      ]);
}

// À CHAQUE MISE À JOUR : remplacer cette liste par les titres modifiés.
const nouveautes = <String>{'Outils', 'Logiciels', 'Tickets', 'Facturation', 'Demander une solution', 'Nos techniciens', 'Ma fiche et mes compétences', 'Fiches des techniciens', 'Comment ça marche ?', 'Bloquer les pubs'};

class Nouveau extends StatelessWidget {
  const Nouveau({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
            color: Colors.pinkAccent,
            borderRadius: BorderRadius.circular(10)),
        child: const Text('NOUVEAU',
            style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold)),
      );
}

class Bonjour extends StatelessWidget {
  const Bonjour({super.key});
  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final uid = monUid();
        if (uid == null) return const SizedBox.shrink();
        return StreamBuilder(
          key: ValueKey(uid),
          stream: base('users/$uid/nom').onValue,
          builder: (context, snap) {
            // On attend le nom pour éviter un « Bonjour » qui clignote.
            if (!snap.hasData && !snap.hasError) {
              return const SizedBox.shrink();
            }
            final nom = '${snap.data?.snapshot.value ?? ''}'.trim();
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                '${nom.isEmpty ? 'Bonjour' : 'Bonjour $nom'}, comment RépareToi peut-il t’être utile aujourd’hui ?',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            );
          },
        );
      },
    );
  }
}

Future<void> deconnecter() async {
  final auth = FirebaseAuth.instance;
  final uid = auth.currentUser?.uid;
  if (uid != null) {
    await base('techs/$uid').remove().catchError((_) {});
  }
  await auth.signOut();
  await auth.signInAnonymously();
}

class BoutonsCompte extends StatelessWidget {
  final bool entete; // version compacte pour le haut du site sur ordinateur
  const BoutonsCompte({this.entete = false, super.key});

  // Équipe ou courriel à valider : page avec les outils. Client : son dossier.
  Future<void> monCompte(BuildContext context) async {
    final equipe = await estEquipe();
    if (!context.mounted) return;
    final valide = FirebaseAuth.instance.currentUser?.emailVerified == true;
    aller(context,
        equipe || !valide ? const Compte() : const MonDossier());
  }

  // Côte à côte, ou l’un sous l’autre sur un petit écran.
  Widget deux(BuildContext context, Widget a, Widget b) =>
      MediaQuery.sizeOf(context).width < 380
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [a, const SizedBox(height: 8), b])
          : Row(children: [
              Expanded(child: a),
              const SizedBox(width: 12),
              Expanded(child: b),
            ]);

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(minimumSize: const Size(0, 52));
    return StreamBuilder(
      stream: firebaseOk ? FirebaseAuth.instance.authStateChanges() : null,
      builder: (context, snap) {
        if (monUid() == null) {
          final entrer = FilledButton.icon(
            style: style,
            icon: const Icon(Icons.login),
            label: const Text('Connexion'),
            onPressed: () => aller(context, const Compte()),
          );
          final creer = OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
            icon: const Icon(Icons.person_add),
            label: const Text('Créer un compte'),
            onPressed: () =>
                aller(context, const Compte(creation: true)),
          );
          if (entete) {
            return Row(mainAxisSize: MainAxisSize.min, children: [
              TextButton.icon(
                  icon: const Icon(Icons.login),
                  label: const Text('Connexion'),
                  onPressed: () => allerMenu(context, const Compte())),
              const SizedBox(width: 6),
              FilledButton(
                  onPressed: () =>
                      allerMenu(context, const Compte(creation: true)),
                  child: const Text('Créer un compte')),
            ]);
          }
          return deux(context, entrer, creer);
        }
        if (entete) {
          return Row(mainAxisSize: MainAxisSize.min, children: [
            FilledButton.icon(
                icon: const Icon(Icons.person),
                label: const Text('Mon compte'),
                onPressed: () => monCompte(context)),
            IconButton(
                tooltip: 'Déconnexion',
                icon: const Icon(Icons.logout),
                onPressed: deconnecter),
          ]);
        }
        final compte = FilledButton.icon(
          style: style,
          icon: const Icon(Icons.account_circle),
          label: const Text('Mon compte'),
          onPressed: () => monCompte(context),
        );
        final sortie = OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
          icon: const Icon(Icons.logout),
          label: const Text('Déconnexion'),
          onPressed: deconnecter,
        );
        return deux(context, compte, sortie);
      },
    );
  }
}

const fournisseurs = <String, String>{
  'videotron': 'Vidéotron',
  'bell': 'Bell',
  'telus': 'Telus',
  'rogers': 'Rogers',
  'fizz': 'Fizz',
  'cogeco': 'Cogeco',
  'koodo': 'Koodo',
  'virgin': 'Virgin Plus',
};

const etats = <String, (String, Color)>{
  'probleme': ('Problèmes signalés', Colors.orange),
  'panne': ('En panne', Colors.red),
};

// Une alerte disparaît après 24 h pour ne pas afficher une vieille panne.
bool alerteActive(DataSnapshot? d) {
  final date = d?.child('date').value;
  return d != null &&
      etats.containsKey(d.child('statut').value) &&
      date is int &&
      DateTime.now().millisecondsSinceEpoch - date < 86400000;
}

String detailAlerte(DataSnapshot d) {
  final x = DateTime.fromMillisecondsSinceEpoch(d.child('date').value as int);
  final region = '${d.child('region').value ?? ''}';
  return '${region.isEmpty ? '' : 'Région : $region · '}'
      'mis à jour à ${x.hour} h ${x.minute.toString().padLeft(2, '0')}';
}

class EtatReseaux extends StatelessWidget {
  const EtatReseaux({super.key});
  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: base('reseaux').onValue,
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final actives = [
          for (final e in fournisseurs.entries)
            if (alerteActive(snap.data!.snapshot.child(e.key))) e
        ];
        return Card(
          child: Column(children: [
            for (final e in actives)
              Builder(builder: (context) {
                final d = snap.data!.snapshot.child(e.key);
                final etat = etats[d.child('statut').value]!;
                return ListTile(
                  leading: Icon(Icons.warning, color: etat.$2),
                  title: Text('${e.value} : ${etat.$1.toLowerCase()}'),
                  subtitle: Text(detailAlerte(d)),
                  onTap: () => aller(context, const Reseaux()),
                );
              }),
            ListTile(
              leading: const Icon(Icons.cell_tower),
              title: const Text('État des réseaux'),
              subtitle: actives.isEmpty
                  ? const Text('Aucune panne signalée par notre équipe')
                  : null,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (nouveautes.contains('État des réseaux')) const Nouveau(),
                const Icon(Icons.chevron_right),
              ]),
              onTap: () => aller(context, const Reseaux()),
            ),
          ]),
        );
      },
    );
  }
}

class Reseaux extends StatelessWidget {
  const Reseaux({super.key});

  Future<void> modifier(
      BuildContext context, String cle, String nom, DataSnapshot d) async {
    var statut = alerteActive(d) ? '${d.child('statut').value}' : 'ok';
    final region = TextEditingController(
        text: alerteActive(d) ? '${d.child('region').value ?? ''}' : '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, maj) => AlertDialog(
          title: Text(nom),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final v in const {
                'ok': 'Rien à signaler',
                'probleme': 'Problèmes',
                'panne': 'En panne',
              }.entries)
                ChoiceChip(
                    label: Text(v.value),
                    selected: statut == v.key,
                    onSelected: (_) => maj(() => statut = v.key)),
            ]),
            TextField(
                controller: region,
                maxLength: 60,
                decoration: const InputDecoration(
                    labelText: 'Région', hintText: 'ex. Québec')),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Annuler')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await base('reseaux/$cle').set(statut == 'ok'
          ? null
          : {
              'statut': statut,
              'region': region.text.trim(),
              'date': ServerValue.timestamp,
            });
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('La modification a échoué : $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Membres(
      () => Page('État des réseaux', [
        const Text(
            'Ces informations sont inscrites par l’équipe RépareToi. Ce n’est pas un état officiel des compagnies.',
            textAlign: TextAlign.center),
        const SizedBox(height: 12),
        if (!firebaseOk)
          const Text('Service indisponible.')
        else
          FutureBuilder(
            future: estEquipe(),
            builder: (context, equipe) => StreamBuilder(
              stream: base('reseaux').onValue,
              builder: (context, snap) {
                if (snap.hasError) return const Text('Accès refusé.');
                if (!snap.hasData) return const LinearProgressIndicator();
                return Column(children: [
                  for (final e in fournisseurs.entries)
                    Builder(builder: (context) {
                      final d = snap.data!.snapshot.child(e.key);
                      final etat = alerteActive(d)
                          ? etats[d.child('statut').value]
                          : null;
                      return Card(
                        child: ListTile(
                          leading: Icon(Icons.circle,
                              color: etat?.$2 ?? Colors.green),
                          title: Text(e.value),
                          subtitle: Text(etat == null
                              ? 'Aucune panne signalée'
                              : '${etat.$1} · ${detailAlerte(d)}'),
                          trailing: equipe.data == true
                              ? const Icon(Icons.edit)
                              : null,
                          onTap: equipe.data == true
                              ? () => modifier(context, e.key, e.value, d)
                              : null,
                        ),
                      );
                    }),
                ]);
              },
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.open_in_new),
          label: const Text('Vérifier les signalements sur Downdetector'),
          onPressed: () => launchUrl(Uri.parse('https://downdetector.ca/')),
        ),
      ]));
}

// ───────────── Espace client ─────────────

typedef Champ = (String cle, String libelle, int lignes);

class Saisie extends StatefulWidget {
  final String titre;
  final List<Champ> champs;
  const Saisie(this.titre, this.champs, {super.key});
  @override
  State<Saisie> createState() => _SaisieState();
}

class _SaisieState extends State<Saisie> {
  late final saisies = {
    for (final c in widget.champs) c.$1: TextEditingController()
  };
  String erreur = '';

  @override
  void dispose() {
    for (final c in saisies.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.titre),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final c in widget.champs)
              TextField(
                  controller: saisies[c.$1],
                  minLines: c.$3,
                  maxLines: c.$3,
                  maxLength: c.$3 > 1 ? 1000 : 100,
                  decoration: InputDecoration(labelText: c.$2)),
            Text(erreur),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () {
                final v = {
                  for (final e in saisies.entries) e.key: e.value.text.trim()
                };
                // Le premier champ est obligatoire.
                if (v[widget.champs.first.$1]!.isEmpty) {
                  setState(() => erreur =
                      'Remplis le champ « ${widget.champs.first.$2} ».');
                  return;
                }
                Navigator.pop(context, v);
              },
              child: const Text('Enregistrer')),
        ],
      );
}

Future<Map<String, String>?> saisir(
        BuildContext context, String titre, List<Champ> champs) =>
    showDialog<Map<String, String>>(
        context: context,
        barrierDismissible: false,
        builder: (_) => Saisie(titre, champs));

Future<void> tenter(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('L’opération a échoué : $e')));
    }
  }
}

// Affiche les éléments d'un chemin, les plus récents en premier.
Widget elements(String chemin, String vide, Widget Function(DataSnapshot) carte) =>
    StreamBuilder(
      stream: base(chemin).onValue,
      builder: (context, snap) {
        if (snap.hasError) return const Text('Accès refusé.');
        if (!snap.hasData) return const LinearProgressIndicator();
        final liste = snap.data!.snapshot.children.toList().reversed.toList();
        if (liste.isEmpty) {
          return Padding(
              padding: const EdgeInsets.all(12), child: Text(vide));
        }
        return Column(children: [for (final d in liste) carte(d)]);
      },
    );

String valeur(DataSnapshot d, String cle) => '${d.child(cle).value ?? ''}';

String jourTexte(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// Ce que le navigateur accepte de dire sur le téléphone. Tout n’est pas
// disponible : l’iPhone en donne beaucoup moins qu’Android.
Future<Map<String, String>> lireTelephone() async {
  final infos = <String, String>{};
  void essayer(void Function() lire) {
    try {
      lire();
    } catch (_) {}
  }

  JSObject? nav;
  essayer(() => nav = globalContext['navigator'] as JSObject?);
  final n = nav;
  if (n == null) return infos;
  var agent = '';
  essayer(() => agent = (n['userAgent'] as JSString).toDart);

  final ios = RegExp(r'OS (\d+)[_.](\d+)').firstMatch(agent);
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    if (ios != null) infos['Système'] = 'iOS ${ios[1]}.${ios[2]} (environ)';
  } else {
    infos['Système'] = 'Android';
  }

  // Chrome sur Android : modèle et version exacte.
  try {
    final donnees = n['userAgentData'] as JSObject?;
    if (donnees != null) {
      final r = await donnees
          .callMethod<JSPromise<JSObject>>('getHighEntropyValues'.toJS,
              <JSString>['model'.toJS, 'platformVersion'.toJS].toJS)
          .toDart;
      final modele = (r['model'] as JSString?)?.toDart ?? '';
      final v = (r['platformVersion'] as JSString?)?.toDart ?? '';
      if (modele.isNotEmpty) infos['Modèle'] = modele;
      if (v.isNotEmpty && defaultTargetPlatform == TargetPlatform.android) {
        infos['Système'] = 'Android ${v.split('.').first}';
      }
    }
  } catch (_) {}

  essayer(() {
    final m = n['deviceMemory'] as JSNumber?;
    if (m != null) {
      final g = m.toDartDouble;
      infos['Mémoire vive (environ)'] =
          g >= 8 ? '8 Go ou plus' : '${g.toStringAsFixed(0)} Go';
    }
  });
  essayer(() {
    final c = n['hardwareConcurrency'] as JSNumber?;
    if (c != null) infos['Cœurs du processeur'] = '${c.toDartInt}';
  });
  try {
    if (n.has('getBattery')) {
      final b = await n
          .callMethod<JSPromise<JSObject>>('getBattery'.toJS)
          .toDart;
      final niveau = (b['level'] as JSNumber).toDartDouble;
      infos['Batterie au moment du test'] = '${(niveau * 100).round()} %';
    }
  } catch (_) {}
  essayer(() {
    infos['Navigateur'] = agent.contains('SamsungBrowser')
        ? 'Samsung Internet'
        : agent.contains('CriOS') ||
                (agent.contains('Chrome') && !agent.contains('Edg'))
            ? 'Chrome'
            : agent.contains('Firefox') || agent.contains('FxiOS')
                ? 'Firefox'
                : agent.contains('Safari')
                    ? 'Safari'
                    : 'Autre';
  });
  return infos;
}

class Appareils extends StatelessWidget {
  final String uid;
  const Appareils(this.uid, {super.key});

  Future<void> ajouter(BuildContext context) async {
    final v = await saisir(context, 'Nouvel appareil', const [
      ('nom', 'Appareil (ex. portable, imprimante)', 1),
      ('modele', 'Marque et modèle', 1),
      ('achat', 'Date d’achat (AAAA-MM-JJ)', 1),
      ('garantie', 'Fin de garantie (AAAA-MM-JJ)', 1),
      ('notes', 'Notes (aucun mot de passe)', 3),
    ]);
    if (v == null || !context.mounted) return;
    await tenter(
        context, () => base('dossier/$uid/appareils').push().set(v));
  }

  Future<void> detecter(BuildContext context) async {
    final ecran = MediaQuery.sizeOf(context);
    final densite = MediaQuery.devicePixelRatioOf(context);
    final infos = await lireTelephone();
    if (!context.mounted) return;
    infos['Écran (environ)'] =
        '${(ecran.width * densite).round()} × ${(ecran.height * densite).round()} points';
    final modele = infos.remove('Modèle') ??
        (defaultTargetPlatform == TargetPlatform.iOS
            ? 'iPhone ou iPad'
            : 'Téléphone Android');
    final notes = [for (final e in infos.entries) '${e.key} : ${e.value}']
        .join('\n');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ajouter ce téléphone ?'),
        content: SingleChildScrollView(
            child: Text('$modele\n$notes\n\n'
                'Ton équipe de soutien pourra voir ces informations.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Ajouter')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await tenter(
        context,
        () => base('dossier/$uid/appareils').push().set({
              'nom': 'Cellulaire',
              'modele': modele,
              'notes': notes,
            }));
  }

  @override
  Widget build(BuildContext context) => Page('Mes appareils', [
        if (uid == monUid())
          FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un appareil'),
              onPressed: () => ajouter(context)),
        if (uid == monUid() &&
            (defaultTargetPlatform == TargetPlatform.android ||
                defaultTargetPlatform == TargetPlatform.iOS))
          OutlinedButton.icon(
              icon: const Icon(Icons.smartphone),
              label: const Text('Détecter ce téléphone'),
              onPressed: () => detecter(context)),
        elements(
            'dossier/$uid/appareils',
            'Aucun appareil pour le moment.',
            (d) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.devices),
                    title: Text(valeur(d, 'nom')),
                    subtitle: Text([
                      valeur(d, 'modele'),
                      if (valeur(d, 'achat').isNotEmpty)
                        'Achat : ${valeur(d, 'achat')}',
                      if (valeur(d, 'garantie').isNotEmpty)
                        'Garantie : ${valeur(d, 'garantie')}',
                      valeur(d, 'notes'),
                    ].where((l) => l.isNotEmpty).join('\n')),
                    trailing: uid == monUid()
                        ? IconButton(
                            tooltip: 'Supprimer',
                            icon: const Icon(Icons.delete),
                            onPressed: () =>
                                tenter(context, () => d.ref.remove()))
                        : null,
                  ),
                )),
      ]);
}

class RendezVous extends StatefulWidget {
  const RendezVous({super.key});
  @override
  State<RendezVous> createState() => _RendezVousState();
}

class _RendezVousState extends State<RendezVous> {
  final sujet = TextEditingController();
  String? jour, plage;
  String type = 'Sur place', message = '';

  @override
  void dispose() {
    sujet.dispose();
    super.dispose();
  }

  // Les 10 prochains jours de semaine.
  List<(String, String)> get jours {
    const noms = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.'];
    final liste = <(String, String)>[];
    var d = DateTime.now();
    while (liste.length < 10) {
      d = DateTime(d.year, d.month, d.day + 1);
      if (d.weekday <= 5) {
        liste.add((jourTexte(d), '${noms[d.weekday - 1]} ${d.day}/${d.month}'));
      }
    }
    return liste;
  }

  Widget puces(List<(String, String)> choix, String? choisi,
          void Function(String) action) =>
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in choix)
          ChoiceChip(
              label: Text(c.$2),
              selected: choisi == c.$1,
              onSelected: (_) => setState(() => action(c.$1))),
      ]);

  Future<void> demander() async {
    if (jour == null || plage == null || sujet.text.trim().isEmpty) {
      setState(() => message = 'Choisis un jour, une plage et écris le sujet.');
      return;
    }
    await tenter(context, () async {
      await base('dossier/${monUid()}/rdv').push().set({
        'jour': jour,
        'plage': plage,
        'type': type,
        'sujet': sujet.text.trim(),
        'statut': 'Demandé',
      });
      sujet.clear();
      if (mounted) {
        setState(() => message =
            'Demande envoyée. Attends la confirmation avant de compter dessus.');
      }
    });
  }

  @override
  Widget build(BuildContext context) => Page('Mes rendez-vous', [
        const Text('Jour souhaité'),
        puces(jours, jour, (v) => jour = v),
        const SizedBox(height: 12),
        const Text('Plage'),
        puces(const [
          ('Avant-midi', 'Avant-midi'),
          ('Après-midi', 'Après-midi'),
          ('Soir', 'Soir'),
        ], plage, (v) => plage = v),
        const SizedBox(height: 12),
        puces(const [
          ('Sur place', 'Sur place'),
          ('À distance', 'À distance'),
        ], type, (v) => type = v),
        TextField(
            controller: sujet,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Sujet')),
        FilledButton(
            onPressed: demander, child: const Text('Demander ce rendez-vous')),
        if (message.isNotEmpty) Text(message),
        const Divider(height: 32),
        elements(
            'dossier/${monUid()}/rdv',
            'Aucun rendez-vous.',
            (d) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.event),
                    title: Text(
                        '${valeur(d, 'jour')} · ${valeur(d, 'plage')} : ${valeur(d, 'statut')}'),
                    subtitle: Text(
                        '${valeur(d, 'type')} · ${valeur(d, 'sujet')}'),
                    trailing: const {'Demandé', 'Confirmé'}
                            .contains(valeur(d, 'statut'))
                        ? TextButton(
                            onPressed: () => tenter(context,
                                () => d.ref.update({'statut': 'Annulé'})),
                            child: const Text('Annuler'))
                        : null,
                  ),
                )),
      ]);
}

class Rappels extends StatelessWidget {
  const Rappels({super.key});

  // clé : (titre, nombre de jours, conseil)
  static const taches = <String, (String, int, String)>{
    'sauvegarde': ('Sauvegarder mes fichiers', 7, 'Voir « Protéger vos données ».'),
    'maj': ('Faire les mises à jour', 30, 'Windows, cellulaire et navigateur.'),
    'nettoyage': ('Nettoyer l’ordinateur', 180, 'Dépoussiérage, ordinateur éteint et débranché.'),
    'antivirus': ('Vérifier l’antivirus', 365, 'Abonnement et date de renouvellement.'),
  };

  @override
  Widget build(BuildContext context) {
    final chemin = 'dossier/${monUid()}/rappels';
    return Page('Rappels d’entretien', [
      const Text(
          'Les rappels s’affichent ici et sur l’accueil. Aucun courriel n’est envoyé.'),
      StreamBuilder(
        stream: base(chemin).onValue,
        builder: (context, snap) {
          if (!snap.hasData) return const LinearProgressIndicator();
          return Column(children: [
            for (final t in taches.entries)
              Builder(builder: (context) {
                final v = snap.data!.snapshot.child(t.key).value;
                final du = enRetard(v, t.value.$2);
                return Card(
                  child: ListTile(
                    leading: Icon(du ? Icons.notification_important : Icons.check_circle,
                        color: du ? Colors.orange : Colors.green),
                    title: Text(t.value.$1),
                    subtitle: Text('${t.value.$3}\n'
                        '${v is int ? 'Dernière fois : ${jourTexte(DateTime.fromMillisecondsSinceEpoch(v))}' : 'Jamais noté'}'),
                    trailing: TextButton(
                        onPressed: () => tenter(
                            context,
                            () => base('$chemin/${t.key}')
                                .set(ServerValue.timestamp)),
                        child: const Text('Fait')),
                  ),
                );
              }),
          ]);
        },
      ),
    ]);
  }
}

bool enRetard(Object? dernier, int jours) =>
    dernier is! int ||
    DateTime.now().millisecondsSinceEpoch - dernier > jours * 86400000;

class Documents extends StatelessWidget {
  final String uid;
  final bool equipe;
  const Documents(this.uid, {this.equipe = false, super.key});

  Future<void> creer(BuildContext context, String type) async {
    final v = await saisir(context, type, [
      const ('titre', 'Titre', 1),
      if (type == 'Rapport') ...const [
        ('fait', 'Ce qui a été fait', 4),
        ('pieces', 'Pièces changées', 2),
        ('conseils', 'Recommandations', 3),
      ] else ...const [
        ('fait', 'Détail', 5),
        ('montant', 'Montant total avec taxes', 1),
      ],
    ]);
    if (v == null || !context.mounted) return;
    await tenter(
        context,
        () => base('dossier/$uid/documents').push().set({
              ...v,
              'type': type,
              'date': jourTexte(DateTime.now()),
              'statut': type == 'Soumission'
                  ? 'En attente'
                  : type == 'Facture'
                      ? 'À payer'
                      : 'Terminé',
            }));
  }

  Widget carte(BuildContext context, DataSnapshot d) {
    final type = valeur(d, 'type');
    final statut = valeur(d, 'statut');
    return Card(
      child: ExpansionTile(
        leading: Icon(type == 'Rapport' ? Icons.assignment : Icons.receipt_long),
        title: Text('$type : ${valeur(d, 'titre')}'),
        subtitle: Text('${valeur(d, 'date')} · $statut'),
        childrenPadding: const EdgeInsets.all(12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText([
            valeur(d, 'fait'),
            if (valeur(d, 'pieces').isNotEmpty) 'Pièces : ${valeur(d, 'pieces')}',
            if (valeur(d, 'conseils').isNotEmpty)
              'Recommandations : ${valeur(d, 'conseils')}',
            if (valeur(d, 'montant').isNotEmpty)
              'Montant : ${valeur(d, 'montant')}',
          ].join('\n\n')),
          if (!equipe && type == 'Soumission' && statut == 'En attente')
            Wrap(spacing: 8, children: [
              FilledButton(
                  onPressed: () => tenter(context,
                      () => d.ref.update({'statut': 'Approuvée'})),
                  child: const Text('Approuver')),
              OutlinedButton(
                  onPressed: () => tenter(
                      context, () => d.ref.update({'statut': 'Refusée'})),
                  child: const Text('Refuser')),
            ]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      Page(equipe ? 'Documents du client' : 'Rapports et factures', [
        if (equipe)
          FutureBuilder(
            future: estAdmin(),
            builder: (context, admin) =>
                Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in [
                'Rapport',
                if (admin.data == true) 'Soumission',
              ])
                FilledButton.tonalIcon(
                    icon: const Icon(Icons.add),
                    label: Text(t),
                    onPressed: () => creer(context, t)),
              if (admin.data == true)
                FilledButton.icon(
                    icon: const Icon(Icons.request_quote),
                    label: const Text('Facture'),
                    onPressed: () => aller(context, EditeurFacture(uid))),
            ]),
          ),
        elements('dossier/$uid/documents', 'Aucun document pour le moment.',
            (d) => carte(context, d)),
      ]);
}

class Bilan extends StatefulWidget {
  const Bilan({super.key});
  @override
  State<Bilan> createState() => _BilanState();
}

class _BilanState extends State<Bilan> {
  // (question, conseil si la réponse est non)
  static const questions = [
    ('As-tu fait une sauvegarde depuis 7 jours ?', 'Fais une sauvegarde sur un disque externe ou dans le nuage.'),
    ('As-tu une copie ailleurs que sur ton ordinateur ?', 'Applique la règle 3-2-1.'),
    ('La double vérification est-elle activée sur ton courriel ?', 'Active-la : voir Formation.'),
    ('Utilises-tu un mot de passe différent par site ?', 'Utilise un gestionnaire de mots de passe.'),
    ('Tes appareils sont-ils à jour ?', 'Mets à jour Windows, le cellulaire et le navigateur.'),
    ('Un antivirus est-il actif ?', 'Vérifie Microsoft Defender ou ton antivirus.'),
  ];
  final reponses = <int, bool>{};

  @override
  Widget build(BuildContext context) {
    final complet = reponses.length == questions.length;
    final note = reponses.values.where((v) => v).length;
    return Page('Bilan de santé', [
      for (var i = 0; i < questions.length; i++)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Text(questions[i].$1, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final r in const [true, false])
                  ChoiceChip(
                      label: Text(r ? 'Oui' : 'Non'),
                      selected: reponses[i] == r,
                      onSelected: (_) => setState(() => reponses[i] = r)),
              ]),
            ]),
          ),
        ),
      if (complet)
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: ListTile(
            title: Text('Ta note : $note sur ${questions.length}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(note == questions.length
                ? 'Excellent ! Continue comme ça.'
                : [
                    for (var i = 0; i < questions.length; i++)
                      if (reponses[i] == false) '• ${questions[i].$2}'
                  ].join('\n')),
          ),
        ),
    ]);
  }
}

class DossierClient extends StatelessWidget {
  final String uid;
  const DossierClient(this.uid, {super.key});
  @override
  Widget build(BuildContext context) => Page('Dossier du client', [
        CreditsEquipe(uid),
        option(context, Icons.devices, 'Appareils du client', Appareils(uid)),
        option(context, Icons.computer, 'Caractéristiques de ses ordinateurs',
            OrdisClient(uid)),
        option(context, Icons.network_check, 'Tests de vitesse',
            TestsVitesse(uid)),
        option(context, Icons.receipt_long, 'Rapports, soumissions, factures',
            Documents(uid, equipe: true)),
        option(context, Icons.mail, 'Écrire au client',
            Clavardage(uid, technicien: true)),
      ]);
}

class RendezVousEquipe extends StatelessWidget {
  const RendezVousEquipe({super.key});
  @override
  Widget build(BuildContext context) => Page('Rendez-vous des clients', [
        StreamBuilder(
          stream: base('dossier').onValue,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste = [
              for (final c in snap.data!.snapshot.children)
                for (final r in c.child('rdv').children)
                  if (r.child('statut').value == 'Demandé' ||
                      r.child('statut').value == 'Confirmé')
                    (c.key!, r)
            ]..sort((a, b) =>
                valeur(a.$2, 'jour').compareTo(valeur(b.$2, 'jour')));
            if (liste.isEmpty) return const Text('Aucun rendez-vous.');
            return Column(children: [
              for (final (uid, r) in liste)
                Card(
                  child: ListTile(
                    leading: IconButton(
                        tooltip: 'Dossier du client',
                        icon: const Icon(Icons.folder_shared),
                        onPressed: () => aller(context, DossierClient(uid))),
                    title: Text(
                        '${valeur(r, 'jour')} · ${valeur(r, 'plage')} : ${valeur(r, 'statut')}'),
                    subtitle: Text(
                        '${valeur(r, 'type')} · ${valeur(r, 'sujet')}'),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) => tenter(
                          context, () => r.ref.update({'statut': v})),
                      itemBuilder: (_) => [
                        for (final v in ['Confirmé', 'Refusé', 'Terminé'])
                          PopupMenuItem(value: v, child: Text(v)),
                      ],
                    ),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

// Accueil : rendez-vous à confirmer (équipe) ou rappels à faire (client).
class AlerteSuivi extends StatelessWidget {
  const AlerteSuivi({super.key});

  Widget carte(BuildContext context, IconData icone, int n, String titre,
          Widget page) =>
      Card(
        child: ListTile(
          leading: Badge(label: Text('$n'), child: Icon(icone, size: 32)),
          title: Text(titre),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => aller(context, page),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final uid = monUid();
        if (uid == null) return const SizedBox.shrink();
        return FutureBuilder(
          key: ValueKey(uid),
          future: estEquipe(),
          builder: (context, e) {
            if (!e.hasData) return const SizedBox.shrink();
            final equipe = e.data!;
            return StreamBuilder(
              key: ValueKey('$uid $equipe'),
              stream: base(equipe ? 'dossier' : 'dossier/$uid/rappels').onValue,
              builder: (context, snap) {
                final d = snap.data?.snapshot;
                if (d == null) return const SizedBox.shrink();
                if (equipe) {
                  var n = 0;
                  for (final c in d.children) {
                    n += c
                        .child('rdv')
                        .children
                        .where((r) => r.child('statut').value == 'Demandé')
                        .length;
                  }
                  return n == 0
                      ? const SizedBox.shrink()
                      : carte(context, Icons.event, n,
                          'Rendez-vous à confirmer', const RendezVousEquipe());
                }
                // Seulement les rappels que le client a déjà commencé à suivre.
                final n = Rappels.taches.entries.where((t) {
                  final v = d.child(t.key).value;
                  return v != null && enRetard(v, t.value.$2);
                }).length;
                return n == 0
                    ? const SizedBox.shrink()
                    : carte(context, Icons.build_circle, n,
                        'Entretien à faire', const Rappels());
              },
            );
          },
        );
      },
    );
  }
}

const outilsTech = <Tuile>[
  Tuile('Ma fiche et mes compétences', Icons.badge, page: MaFiche()),
  Tuile('Tickets et rapports', Icons.confirmation_number, page: Tickets()),
  Tuile('Questions à répondre', Icons.help_center, page: QuestionsEquipe()),
  Tuile('Messagerie', Icons.chat, page: Conversations()),
  Tuile('Soutien à distance', Icons.screen_share, page: ListeTech('distance')),
  Tuile('Problèmes corrigés', Icons.build_circle, page: ListeTech('corriges')),
  Tuile('Rendez-vous des clients', Icons.event, page: RendezVousEquipe()),
  Tuile('Ordinateurs des clients', Icons.computer, page: OrdisEquipe()),
  Tuile('Ajouter dans Apprendre', Icons.post_add, page: Conseils()),
];

class PanneauTech extends StatelessWidget {
  const PanneauTech({super.key});
  @override
  Widget build(BuildContext context) => Page('Panneau technicien', [
        grille(const [
          ...outilsTech,
          Tuile('Inviter quelqu’un', Icons.person_add_alt_1,
              page: InviterEquipe()),
          Tuile('Satisfaction des clients', Icons.star, page: RetoursClients()),
          Tuile('Ma disponibilité', Icons.toggle_on, page: EspaceTech()),
        ]),
      ]);
}

// Boutons à côté du logo, selon les droits du compte connecté.
class AccesEquipe extends StatelessWidget {
  const AccesEquipe({super.key});

  Widget bouton(BuildContext context, IconData i, String titre, Widget page) =>
      Padding(
        padding: const EdgeInsets.only(left: 8),
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              visualDensity: VisualDensity.compact),
          icon: Icon(i, size: 18),
          label: Text(titre),
          onPressed: () => aller(context, page),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final uid = monUid();
        if (uid == null) return const SizedBox.shrink();
        return FutureBuilder(
          key: ValueKey('admin $uid'),
          future: base('admins/$uid').get(),
          builder: (context, admin) => StreamBuilder(
            key: ValueKey('profil $uid'),
            stream: base('users/$uid').onValue,
            builder: (context, profil) {
              final p = profil.data?.snapshot;
              final tech = p?.child('role').value == 'tech' &&
                  p?.child('actif').value != false &&
                  FirebaseAuth.instance.currentUser?.emailVerified == true;
              return Row(mainAxisSize: MainAxisSize.min, children: [
                if (admin.data?.value == true)
                  bouton(context, Icons.admin_panel_settings, 'Admin',
                      const PanelAdmin()),
                if (tech)
                  bouton(context, Icons.engineering, 'Technicien',
                      const PanneauTech()),
              ]);
            },
          ),
        );
      },
    );
  }
}

class OrdisEquipe extends StatefulWidget {
  const OrdisEquipe({super.key});
  @override
  State<OrdisEquipe> createState() => _OrdisEquipeState();
}

class _OrdisEquipeState extends State<OrdisEquipe> {
  String recherche = '';
  late final flux = base('dossier').onValue;

  @override
  Widget build(BuildContext context) => Page('Ordinateurs des clients', [
        TextField(
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Nom, courriel ou modèle'),
            onChanged: (v) => setState(() => recherche = v.toLowerCase())),
        StreamBuilder(
          stream: flux,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final cartes = <Widget>[];
            for (final c in snap.data!.snapshot.children) {
              final ordis = c.child('ordis').children.toList();
              if (ordis.isEmpty) continue;
              final nom = valeur(c.child('profil'), 'nom');
              final courrielClient = valeur(c.child('profil'), 'courriel');
              final modeles =
                  ordis.map((d) => valeur(d, 'ordinateur')).join(', ');
              if (!'$nom $courrielClient $modeles'
                  .toLowerCase()
                  .contains(recherche)) {
                continue;
              }
              cartes.add(Card(
                child: ListTile(
                  leading: const Icon(Icons.computer),
                  title: Text(nom.isEmpty ? 'Client (nom inconnu)' : nom),
                  subtitle: Text('$courrielClient\n$modeles'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => aller(context, DossierClient(c.key!)),
                ),
              ));
            }
            if (cartes.isEmpty) return const Text('Aucun ordinateur trouvé.');
            return Column(children: cartes);
          },
        ),
      ]);
}

Widget logoCommanditaire(DataSnapshot d) {
  try {
    return Image.memory(base64Decode(valeur(d, 'logo')),
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => Text(valeur(d, 'nom')));
  } catch (_) {
    return Text(valeur(d, 'nom'));
  }
}

// Section au bas de l’accueil ; rien ne s’affiche sans commanditaire.
class Commanditaires extends StatelessWidget {
  const Commanditaires({super.key});
  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: base('sponsors').onValue,
      builder: (context, snap) {
        final liste = snap.data?.snapshot.children.toList() ?? [];
        if (liste.isEmpty) return const SizedBox.shrink();
        return Column(children: [
          const Divider(height: 40),
          const Text('Nos commanditaires',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Wrap(
              spacing: 16,
              runSpacing: 16,
              alignment: WrapAlignment.center,
              children: [
                for (final d in liste)
                  Tooltip(
                    message: valeur(d, 'nom'),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () =>
                            ouvrirLien(context, valeur(d, 'lien')),
                        child: Container(
                          width: 150,
                          height: 90,
                          padding: const EdgeInsets.all(8),
                          alignment: Alignment.center,
                          child: logoCommanditaire(d),
                        ),
                      ),
                    ),
                  ),
              ]),
        ]);
      },
    );
  }
}

const typesCommandite = ['Commandite', 'Échange de publicité', 'Les deux'];

class ProposerCommandite extends StatefulWidget {
  const ProposerCommandite({super.key});
  @override
  State<ProposerCommandite> createState() => _ProposerCommanditeState();
}

class _ProposerCommanditeState extends State<ProposerCommandite> {
  // (clé, titre, lignes, longueur maximale)
  static const champs = [
    ('entreprise', 'Nom de l’entreprise', 1, 100),
    ('contact', 'Ton nom', 1, 100),
    ('courriel', 'Courriel', 1, 200),
    ('telephone', 'Téléphone (facultatif)', 1, 30),
    ('site', 'Site web ou page Facebook (facultatif)', 1, 300),
    ('pourquoi', 'Pourquoi es-tu intéressé ?', 4, 1500),
    ('aide', 'Comment ton entreprise pourrait-elle aider RépareToi ?', 4, 1500),
  ];
  final saisies = {for (final c in champs) c.$1: TextEditingController()};
  String type = 'Commandite', message = '';
  bool accord = false, enCours = false, envoye = false;

  @override
  void dispose() {
    for (final c in saisies.values) {
      c.dispose();
    }
    super.dispose();
  }

  String lire(String cle) => saisies[cle]!.text.trim();

  Future<void> envoyer() async {
    if (lire('entreprise').isEmpty ||
        lire('contact').isEmpty ||
        !lire('courriel').contains('@') ||
        lire('pourquoi').isEmpty ||
        lire('aide').isEmpty ||
        !accord) {
      setState(() => message =
          'Remplis les champs obligatoires et coche la case.');
      return;
    }
    setState(() {
      enCours = true;
      message = '';
    });
    var ok = false;
    try {
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) await auth.signInAnonymously();
      await base('commandites').push().set({
        for (final c in champs) c.$1: lire(c.$1),
        'type': type,
        'date': jourTexte(DateTime.now()),
      }).timeout(const Duration(seconds: 15));
      ok = true;
    } catch (e) {
      debugPrint('Commandite : $e');
    }
    // Copie par courriel à l’équipe (formulaire « rapport » de Netlify).
    if (ok) {
      try {
        await http.post(Uri.base.resolve('/__forms.html'), body: {
          'form-name': 'rapport',
          'ticket': 'Proposition de commandite',
          'technicien': type,
          'client': lire('entreprise'),
          'rapport': [
            for (final c in champs) '${c.$2} : ${lire(c.$1)}'
          ].join('\n'),
        }).timeout(const Duration(seconds: 20));
      } catch (e) {
        debugPrint('Courriel : $e');
      }
    }
    if (!mounted) return;
    setState(() {
      enCours = false;
      envoye = ok;
      if (!ok) message = 'L’envoi a échoué. Écris-nous à $courriel.';
    });
  }

  @override
  Widget build(BuildContext context) => Page(
      'Devenir commanditaire',
      envoye
          ? const [
              Icon(Icons.check_circle, size: 80, color: Colors.green),
              Text('Merci ! Ta proposition est envoyée. Nous te répondrons.',
                  textAlign: TextAlign.center),
            ]
          : [
              const Text(
                  'Propose une commandite ou un échange de publicité avec RépareToi.',
                  textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final t in typesCommandite)
                  ChoiceChip(
                      label: Text(t),
                      selected: type == t,
                      onSelected: (_) => setState(() => type = t)),
              ]),
              for (final c in champs)
                TextField(
                    controller: saisies[c.$1],
                    maxLines: c.$3,
                    maxLength: c.$4,
                    decoration: InputDecoration(labelText: c.$2)),
              CheckboxListTile(
                  value: accord,
                  onChanged: (v) => setState(() => accord = v ?? false),
                  title: const Text(
                      'J’accepte que RépareToi conserve ces renseignements pour me répondre.')),
              if (message.isNotEmpty)
                Text(message, textAlign: TextAlign.center),
              FilledButton(
                  onPressed: enCours ? null : envoyer,
                  child: const Text('Envoyer ma proposition')),
            ]);
}

class PropositionsCommandite extends StatelessWidget {
  const PropositionsCommandite({super.key});
  @override
  Widget build(BuildContext context) => Page('Propositions de commandite', [
        elements(
            'commandites',
            'Aucune proposition pour le moment.',
            (d) => Card(
                  child: ExpansionTile(
                    title: Text(valeur(d, 'entreprise')),
                    subtitle: Text(
                        '${valeur(d, 'type')} · ${valeur(d, 'date')}'),
                    childrenPadding: const EdgeInsets.all(12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                          '${valeur(d, 'contact')}\n${valeur(d, 'courriel')}\n'
                          '${valeur(d, 'telephone')}\n${valeur(d, 'site')}\n\n'
                          'Pourquoi : ${valeur(d, 'pourquoi')}\n\n'
                          'Comment aider : ${valeur(d, 'aide')}'),
                      Wrap(spacing: 8, children: [
                        TextButton.icon(
                            icon: const Icon(Icons.mail),
                            label: const Text('Répondre'),
                            onPressed: () => launchUrl(Uri.parse(
                                'mailto:${Uri.encodeComponent(valeur(d, 'courriel'))}'
                                '?subject=${Uri.encodeComponent('RépareToi — ta proposition')}'))),
                        TextButton.icon(
                            icon: const Icon(Icons.delete),
                            label: const Text('Supprimer'),
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: const Text(
                                      'Supprimer cette proposition ?'),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(c, false),
                                        child: const Text('Annuler')),
                                    FilledButton(
                                        onPressed: () => Navigator.pop(c, true),
                                        child: const Text('Supprimer')),
                                  ],
                                ),
                              );
                              if (ok == true && context.mounted) {
                                await tenter(context, () => d.ref.remove());
                              }
                            }),
                      ]),
                    ],
                  ),
                )),
      ]);
}

class GererCommanditaires extends StatefulWidget {
  const GererCommanditaires({super.key});
  @override
  State<GererCommanditaires> createState() => _GererCommanditairesState();
}

class _GererCommanditairesState extends State<GererCommanditaires> {
  final nom = TextEditingController();
  final lien = TextEditingController();
  Uint8List? image;
  String? cle; // commanditaire en cours de modification
  String message = '';
  bool enCours = false;

  @override
  void dispose() {
    nom.dispose();
    lien.dispose();
    super.dispose();
  }

  void vider() {
    cle = null;
    image = null;
    nom.clear();
    lien.clear();
  }

  void modifier(DataSnapshot d) {
    setState(() {
      cle = d.key;
      nom.text = valeur(d, 'nom');
      lien.text = valeur(d, 'lien');
      try {
        image = base64Decode(valeur(d, 'logo'));
      } catch (_) {
        image = null;
      }
      message = 'Modification de « ${nom.text} » : voir le formulaire en haut.';
    });
  }

  Future<void> supprimer(DataSnapshot d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Supprimer « ${valeur(d, 'nom')} » ?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await tenter(context, () => d.ref.remove());
    if (mounted && cle == d.key) setState(vider);
  }

  Future<void> choisir() async {
    try {
      // L’image est réduite avant l’envoi.
      final f = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 400,
          maxHeight: 400,
          imageQuality: 85);
      if (f == null) return;
      final octets = await f.readAsBytes();
      if (!mounted) return;
      setState(() {
        if (octets.length > 200000) {
          message = 'Image trop lourde. Choisis un logo plus petit.';
        } else {
          image = octets;
          message = '';
        }
      });
    } catch (e) {
      if (mounted) setState(() => message = 'Image non lue : $e');
    }
  }

  Future<void> ajouter() async {
    var url = lien.text.trim();
    if (url.isNotEmpty && !url.startsWith('http')) url = 'https://$url';
    if (nom.text.trim().isEmpty ||
        image == null ||
        !url.startsWith('https://')) {
      setState(() => message =
          'Écris le nom, choisis le logo et colle le lien (https://…).');
      return;
    }
    setState(() => enCours = true);
    try {
      final donnees = {
        'nom': nom.text.trim(),
        'lien': url,
        'logo': base64Encode(image!),
      };
      final modification = cle != null;
      await (modification
              ? base('sponsors/$cle')
              : base('sponsors').push())
          .set(donnees);
      vider();
      message = modification
          ? 'Modifications enregistrées ✔'
          : 'Commanditaire ajouté ✔';
    } catch (e) {
      message = 'L’enregistrement a échoué. Vérifie les règles Firebase. ($e)';
    }
    if (mounted) setState(() => enCours = false);
  }

  @override
  Widget build(BuildContext context) => Page('Commanditaires', [
        TextField(
            controller: nom,
            maxLength: 60,
            decoration:
                const InputDecoration(labelText: 'Nom du commanditaire')),
        TextField(
            controller: lien,
            decoration: const InputDecoration(
                labelText: 'Lien de sa page Facebook',
                hintText: 'https://www.facebook.com/…')),
        const SizedBox(height: 12),
        OutlinedButton.icon(
            icon: const Icon(Icons.image),
            label: Text(cle == null ? 'Choisir le logo' : 'Changer le logo'),
            onPressed: choisir),
        if (image != null)
          Padding(
              padding: const EdgeInsets.all(8),
              child: Image.memory(image!, height: 90)),
        FilledButton(
            onPressed: enCours ? null : ajouter,
            child: Text(
                cle == null ? 'Ajouter' : 'Enregistrer les modifications')),
        if (cle != null)
          TextButton(
              onPressed: () => setState(() {
                    vider();
                    message = '';
                  }),
              child: const Text('Annuler la modification')),
        if (message.isNotEmpty) Text(message, textAlign: TextAlign.center),
        const Divider(height: 32),
        elements(
            'sponsors',
            'Aucun commanditaire.',
            (d) => Card(
                  child: ListTile(
                    leading: Container(
                        width: 56,
                        height: 56,
                        color: Colors.white,
                        child: logoCommanditaire(d)),
                    title: Text(valeur(d, 'nom')),
                    subtitle: Text(valeur(d, 'lien')),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                          tooltip: 'Modifier',
                          icon: const Icon(Icons.edit),
                          onPressed: () => modifier(d)),
                      IconButton(
                          tooltip: 'Supprimer',
                          icon: const Icon(Icons.delete),
                          onPressed: () => supprimer(d)),
                    ]),
                  ),
                )),
      ]);
}

Widget imageLogiciel(DataSnapshot d) {
  const defaut = Icon(Icons.apps, size: 40, color: Colors.blueGrey);
  try {
    final texte = valeur(d, 'image');
    if (texte.isEmpty) return defaut;
    return Image.memory(base64Decode(texte),
        fit: BoxFit.contain,
        errorBuilder: (context, erreur, trace) => defaut);
  } catch (_) {
    return defaut;
  }
}

Widget cadreLogiciel(DataSnapshot d) => Container(
    width: 56,
    height: 56,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(10)),
    child: imageLogiciel(d));

// Logiciels toujours proposés (liens vers les pages officielles).
// Ceux ajoutés dans « Gérer les logiciels » s’affichent à la suite.
const logicielsDeBase = [
  (
    'AdwCleaner',
    Icons.cleaning_services,
    'Enlève les publicités envahissantes et les programmes indésirables. Pour Windows.',
    'https://www.malwarebytes.com/adwcleaner'
  ),
  (
    'CrystalDiskInfo',
    Icons.storage,
    'Vérifie si ton disque dur ou ton SSD est en bonne santé. Pour Windows.',
    'https://crystalmark.info/en/software/crystaldiskinfo/'
  ),
  (
    'Bitwarden',
    Icons.password,
    'Garde tes mots de passe en sécurité. La version de base est gratuite.',
    'https://bitwarden.com/download/'
  ),
  (
    '7-Zip',
    Icons.folder_zip,
    'Ouvre les fichiers ZIP, RAR et autres. Pour Windows.',
    'https://7-zip.org'
  ),
  (
    'VLC',
    Icons.play_circle,
    'Lit la plupart des vidéos et de la musique. Pour Windows et d’autres appareils.',
    'https://videolan.org/vlc/'
  ),
];

class Logiciels extends StatelessWidget {
  const Logiciels({super.key});
  @override
  Widget build(BuildContext context) => Page('Logiciels', [
        const Text(
            'Des logiciels utiles choisis par l’équipe. '
            'Vérifie toujours ce que tu installes.',
            textAlign: TextAlign.center),
        const SizedBox(height: 12),
        for (final (nom, icone, description, lien) in logicielsDeBase)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      Icon(icone, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(nom,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.bold))),
                    ]),
                    const SizedBox(height: 8),
                    Text(description),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Ouvrir la page officielle'),
                        onPressed: () => ouvrirLien(context, lien)),
                  ]),
            ),
          ),
        if (firebaseOk)
          elements(
              'logiciels',
              '',
              (d) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(children: [
                              cadreLogiciel(d),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Text(valeur(d, 'nom'),
                                      style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold))),
                            ]),
                            if (valeur(d, 'description').isNotEmpty)
                              Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(valeur(d, 'description'))),
                            const SizedBox(height: 8),
                            FilledButton.icon(
                                icon: const Icon(Icons.download),
                                label: const Text('Télécharger'),
                                onPressed: () => launchUrl(
                                    Uri.parse(valeur(d, 'lien')))),
                          ]),
                    ),
                  )),
      ]);
}

class GererLogiciels extends StatefulWidget {
  const GererLogiciels({super.key});
  @override
  State<GererLogiciels> createState() => _GererLogicielsState();
}

class _GererLogicielsState extends State<GererLogiciels> {
  final nom = TextEditingController();
  final description = TextEditingController();
  final lien = TextEditingController();
  Uint8List? image;
  String? cle; // logiciel en cours de modification
  String message = '';
  bool enCours = false;

  @override
  void dispose() {
    nom.dispose();
    description.dispose();
    lien.dispose();
    super.dispose();
  }

  void vider() {
    cle = null;
    image = null;
    nom.clear();
    description.clear();
    lien.clear();
  }

  void modifier(DataSnapshot d) {
    setState(() {
      cle = d.key;
      nom.text = valeur(d, 'nom');
      description.text = valeur(d, 'description');
      lien.text = valeur(d, 'lien');
      try {
        final texte = valeur(d, 'image');
        image = texte.isEmpty ? null : base64Decode(texte);
      } catch (_) {
        image = null;
      }
      message = 'Modification de « ${nom.text} » : voir le formulaire en haut.';
    });
  }

  Future<void> supprimer(DataSnapshot d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Supprimer « ${valeur(d, 'nom')} » ?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await tenter(context, () => d.ref.remove());
    if (mounted && cle == d.key) setState(vider);
  }

  Future<void> choisir() async {
    try {
      final f = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 300,
          maxHeight: 300,
          imageQuality: 85);
      if (f == null) return;
      final octets = await f.readAsBytes();
      if (!mounted) return;
      setState(() {
        if (octets.length > 200000) {
          message = 'Image trop lourde. Choisis une image plus petite.';
        } else {
          image = octets;
          message = '';
        }
      });
    } catch (e) {
      if (mounted) setState(() => message = 'Image non lue : $e');
    }
  }

  Future<void> enregistrer() async {
    var url = lien.text.trim();
    if (url.isNotEmpty && !url.contains('://')) url = 'https://$url';
    if (nom.text.trim().isEmpty ||
        !url.startsWith('https://') ||
        url.length > 500) {
      setState(() => message =
          'Écris le nom et colle un lien sécurisé (https://…).');
      return;
    }
    setState(() => enCours = true);
    try {
      final modification = cle != null;
      await (modification
              ? base('logiciels/$cle')
              : base('logiciels').push())
          .set({
        'nom': nom.text.trim(),
        'description': description.text.trim(),
        'lien': url,
        if (image != null) 'image': base64Encode(image!),
      });
      vider();
      message = modification
          ? 'Modifications enregistrées ✔'
          : 'Logiciel ajouté ✔';
    } catch (e) {
      message = 'L’enregistrement a échoué. Vérifie les règles Firebase. ($e)';
    }
    if (mounted) setState(() => enCours = false);
  }

  @override
  Widget build(BuildContext context) => Page('Gérer les logiciels', [
        TextField(
            controller: nom,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'Nom du logiciel')),
        TextField(
            controller: description,
            maxLength: 300,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Description')),
        TextField(
            controller: lien,
            decoration: const InputDecoration(
                labelText: 'Lien de téléchargement', hintText: 'https://…')),
        const SizedBox(height: 12),
        OutlinedButton.icon(
            icon: const Icon(Icons.image),
            label: Text(image == null ? 'Choisir l’image' : 'Changer l’image'),
            onPressed: choisir),
        if (image != null)
          Padding(
              padding: const EdgeInsets.all(8),
              child: Image.memory(image!, height: 90)),
        FilledButton(
            onPressed: enCours ? null : enregistrer,
            child: Text(
                cle == null ? 'Ajouter' : 'Enregistrer les modifications')),
        if (cle != null)
          TextButton(
              onPressed: () => setState(() {
                    vider();
                    message = '';
                  }),
              child: const Text('Annuler la modification')),
        if (message.isNotEmpty) Text(message, textAlign: TextAlign.center),
        const Divider(height: 32),
        elements(
            'logiciels',
            'Aucun logiciel.',
            (d) => Card(
                  child: ListTile(
                    leading: cadreLogiciel(d),
                    title: Text(valeur(d, 'nom')),
                    subtitle: Text(valeur(d, 'lien')),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                          tooltip: 'Modifier',
                          icon: const Icon(Icons.edit),
                          onPressed: () => modifier(d)),
                      IconButton(
                          tooltip: 'Supprimer',
                          icon: const Icon(Icons.delete),
                          onPressed: () => supprimer(d)),
                    ]),
                  ),
                )),
      ]);
}

// Message affiché sur cellulaire ou tablette, jusqu’à « J’ai compris ».
class AvisCellulaire extends StatefulWidget {
  const AvisCellulaire({super.key});
  @override
  State<AvisCellulaire> createState() => _AvisCellulaireState();
}

class _AvisCellulaireState extends State<AvisCellulaire> {
  static const cle = 'avis_cellulaire_lu';
  bool visible = false;

  bool get mobile =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    if (mobile) verifier();
  }

  Future<void> verifier() async {
    var lu = false;
    try {
      lu = (await SharedPreferences.getInstance()).getBool(cle) ?? false;
    } catch (_) {}
    if (mounted && !lu) setState(() => visible = true);
  }

  Future<void> fermer() async {
    setState(() => visible = false);
    try {
      await (await SharedPreferences.getInstance()).setBool(cle, true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: const Icon(Icons.smartphone),
        title: const Text(
            'Tu utilises un appareil mobile : l’affichage peut varier d’un modèle à l’autre.'),
        subtitle: Align(
            alignment: Alignment.centerRight,
            child: TextButton(
                onPressed: fermer, child: const Text('J’ai compris'))),
      ),
    );
  }
}

class QuiSommesNous extends StatelessWidget {
  const QuiSommesNous({super.key});

  Widget bloc(IconData icone, String titre, String texte) => Card(
        child: ListTile(
          leading: Icon(icone, color: styleActuel().accent, size: 32),
          title: Text(titre,
              style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(texte),
        ),
      );

  List<Widget> presentation() => texteSite('qui').isNotEmpty
      ? [Text(texteSite('qui'), style: const TextStyle(fontSize: 16))]
      : [
        const Text(
            'Chez RépareToi, nous pensons que tu peux régler toi-même tes problèmes informatiques de base, sans payer.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        bloc(Icons.build, 'Répare toi-même',
            'Des solutions simples, étape par étape, et gratuites.'),
        bloc(Icons.school, 'Apprends et évolue',
            'Chaque problème réglé t’aide à mieux comprendre tes appareils.'),
        if (serviceTech.value)
          bloc(Icons.engineering, 'Un technicien quand ça se complique',
              'Si le problème est trop avancé, un technicien est là pour le corriger.'),
        const SizedBox(height: 8),
        if (serviceTech.value)
          Text(
            'Ici, tu paies pour faire régler un vrai problème, pas pour un simple conseil.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, color: styleActuel().accent)),
        const SizedBox(height: 12),
        const Text('RépareToi est une production de RSL Informatique.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
      ];

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: versionContenu,
      builder: (context, _, __) => Page('Qui sommes-nous ?', [
        ...presentation(),
        const SizedBox(height: 12),
        SiTech(
            child: FilledButton(
          onPressed: () =>
              aller(context, const Contact('Question générale')),
          child: const Text('Demander de l’aide'),
        )),
      ]));
}

// Écran de bienvenue à la première visite (mémorisé dans le navigateur).
class Porte extends StatefulWidget {
  const Porte({super.key});
  @override
  State<Porte> createState() => _PorteState();
}

class _PorteState extends State<Porte> {
  static const cle = 'bienvenue_vue';
  bool? vue;

  @override
  void initState() {
    super.initState();
    lire();
  }

  Future<void> lire() async {
    var v = false;
    try {
      v = (await SharedPreferences.getInstance()).getBool(cle) ?? false;
    } catch (_) {}
    if (mounted) setState(() => vue = v);
  }

  Future<void> continuer() async {
    setState(() => vue = true);
    try {
      await (await SharedPreferences.getInstance()).setBool(cle, true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (vue == null) return const Scaffold();
    if (vue!) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final nom = pageDemandee;
        final page = pagePour(nom);
        pageDemandee = null;
        if (mounted && page != null) aller(context, page);
      });
      return const Accueil();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Bienvenue sur RépareToi')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              ...const QuiSommesNous().presentation(),
              const Divider(height: 40),
              texteConfidentialite,
            ]),
          ),
        ),
      ),
      // Toujours visible, sans avoir à défiler jusqu’au bas.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52)),
            onPressed: continuer,
            child: const Text('Continuer'),
          ),
        ),
      ),
    );
  }
}

// Le client efface lui-même son compte et ses données.
class SupprimerCompte extends StatefulWidget {
  const SupprimerCompte({super.key});
  @override
  State<SupprimerCompte> createState() => _SupprimerCompteState();
}

class _SupprimerCompteState extends State<SupprimerCompte> {
  late final Future<bool> estClient = verifier();
  String message = '';
  bool enCours = false;

  // Les comptes admin et technicien sont gérés par l’admin.
  Future<bool> verifier() => estUnClient();

  Future<void> supprimer() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    final google = u.providerData.any((p) => p.providerId == 'google.com');
    final passe = TextEditingController();
    final oui = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Supprimer mon compte ?'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
                'Ton profil, tes demandes, ton clavardage, tes appareils, '
                'rendez-vous, rapports et factures seront effacés du site. '
                'C’est définitif. Garde une copie de tes factures avant.\n\n'
                'Les copies reçues par courriel ne sont pas effacées : '
                'écris à $courriel pour les faire supprimer.'),
            if (!google)
              TextField(
                  controller: passe,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Ton mot de passe pour confirmer')),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Oui, supprimer')),
        ],
      ),
    );
    final motSaisi = passe.text;
    if (oui != true || !mounted) return;
    final navigateur = Navigator.of(context);
    final messages = ScaffoldMessenger.of(context);
    setState(() {
      enCours = true;
      message = '';
    });
    try {
      // On vérifie l’identité AVANT d’effacer quoi que ce soit.
      if (google) {
        await u.reauthenticateWithPopup(GoogleAuthProvider());
      } else {
        await u.reauthenticateWithCredential(EmailAuthProvider.credential(
            email: u.email ?? '', password: motSaisi));
      }
      final uid = u.uid;
      await FirebaseDatabase.instance.ref().update({
        'demandes/$uid': null,
        'tickets/$uid': null,
        'questions/$uid': null,
        'chats/$uid': null,
        'dossier/$uid': null,
        'candidatures/$uid': null,
        'credits/$uid': null,
        'retours/$uid': null,
        'temoignages/$uid': null,
        'users/$uid': null,
      });
      await u.delete();
      try {
        await (await SharedPreferences.getInstance()).remove(cle);
      } catch (_) {}
      await FirebaseAuth.instance.signInAnonymously();
      navigateur.popUntil((r) => r.isFirst);
      messages.showSnackBar(
          const SnackBar(content: Text('Ton compte a été supprimé.')));
    } catch (e) {
      final code = e is FirebaseException ? e.code : '$e';
      if (mounted) {
        setState(() {
          enCours = false;
          message = switch (code) {
            'wrong-password' ||
            'invalid-credential' =>
              'Mot de passe incorrect.',
            'permission-denied' =>
              'Suppression refusée. Écris à $courriel.',
            'network-request-failed' => 'Pas de connexion Internet.',
            _ => 'La suppression a échoué. Code : $code',
          };
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: estClient,
        builder: (context, snap) {
          if (snap.data != true) return const SizedBox.shrink();
          return Column(children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent),
              onPressed: enCours ? null : supprimer,
              icon: const Icon(Icons.delete_forever),
              label: Text(
                  enCours ? 'Suppression…' : 'Supprimer mon compte'),
            ),
            if (message.isNotEmpty)
              Card(child: ListTile(title: Text(message))),
          ]);
        },
      );
}

// ---------- Crédits d’aide ----------
const creditsParInvitation = 10;
const maxInvitations = 10;
const creditsBonusService = 30;
const joursBonus = 30;
// Ce que les crédits permettent d’obtenir : modifie les montants ici.
const tarifsDefaut = <String, int>{
  'Question au technicien par clavardage': 10,
  'Aide à distance, 30 minutes': 30,
  'Aide à distance, 1 heure': 60,
};

// Garde le code reçu dans le lien d’invitation jusqu’à la création du compte.
Future<void> noterInvitation() async {
  try {
    final code = Uri.base.queryParameters['invite'];
    if (code == null || !RegExp(r'^[A-Za-z0-9]{10,128}$').hasMatch(code)) {
      return;
    }
    await (await SharedPreferences.getInstance()).setString('invite', code);
  } catch (_) {}
}

// Donne les crédits à l’invitant dès la première connexion du nouveau compte.
Future<void> reclamerInvitation() async {
  try {
    final p = await SharedPreferences.getInstance();
    var u = FirebaseAuth.instance.currentUser;
    if (u == null || u.isAnonymous) return;
    // Retient les comptes utilisés dans ce navigateur, contre les faux comptes.
    final vus = p.getStringList('comptes_vus') ?? [];
    if (!vus.contains(u.uid)) {
      vus.add(u.uid);
      await p.setStringList('comptes_vus', vus);
    }
    final parrain = p.getString('invite');
    if (parrain == null) return;
    // Un autre compte a déjà servi ici : aucune récompense.
    if (vus.length > 1 || (p.getBool('parrainage_fait') ?? false)) {
      await p.remove('invite');
      return;
    }
    final cree = u.metadata.creationTime;
    // Seulement pour un nouveau compte, pas pour soi-même.
    if (parrain == u.uid ||
        (cree != null && DateTime.now().difference(cree).inDays > 30)) {
      await p.remove('invite');
      return;
    }
    // Le courriel doit être validé. Sinon, on réessaiera plus tard.
    await u.reload();
    u = FirebaseAuth.instance.currentUser;
    if (u == null || !u.emailVerified) return;
    await u.getIdToken(true);
    if (!(await base('filleuls/${u.uid}').get()).exists) {
      await FirebaseDatabase.instance.ref().update({
        'filleuls/${u.uid}': parrain,
        'filleulsDate/${u.uid}': ServerValue.timestamp,
        'credits/$parrain/solde': ServerValue.increment(creditsParInvitation),
        'credits/$parrain/invites': ServerValue.increment(1),
      });
      await p.setBool('parrainage_fait', true);
    }
    await p.remove('invite');
  } catch (_) {
    // On réessaiera à la prochaine visite.
  }
}

List<Widget> historiqueCredits(DataSnapshot credits) => [
      for (final h
          in credits.child('historique').children.toList().reversed.take(10))
        ListTile(
          dense: true,
          title: Text('${h.child('motif').value}'),
          trailing: Text('${h.child('montant').value}'),
          subtitle: Text('${h.child('date').value}'),
        ),
    ];

class CarteCredits extends StatefulWidget {
  const CarteCredits({super.key});
  @override
  State<CarteCredits> createState() => _CarteCreditsState();
}

class _CarteCreditsState extends State<CarteCredits> {
  final String uid = monUid() ?? '';
  late final flux = base('credits/$uid').onValue;

  @override
  void initState() {
    super.initState();
    reclamerInvitation();
  }

  @override
  Widget build(BuildContext context) => SiTech(
      child: Builder(builder: contenuTech));

  Widget contenuTech(BuildContext context) {
    if (uid.isEmpty) return const SizedBox.shrink();
    final lien = '${Uri.base.origin}/?invite=$uid';
    return StreamBuilder(
      stream: flux,
      builder: (context, snap) {
        if (snap.hasError) return const Text('Crédits indisponibles.');
        if (!snap.hasData) return const LinearProgressIndicator();
        final c = snap.data!.snapshot;
        final solde = (c.child('solde').value as num?)?.toInt() ?? 0;
        final invites = (c.child('invites').value as num?)?.toInt() ?? 0;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(children: [
                    Expanded(
                        child: Text('Mes crédits',
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold))),
                    Nouveau(),
                  ]),
                  Text('$solde crédits',
                      style: const TextStyle(
                          fontSize: 34, fontWeight: FontWeight.bold)),
                  const AjouterCredits(),
                  const SizedBox(height: 8),
                  const Text(
                      'Invite quelqu’un : tu reçois $creditsParInvitation crédits '
                      'quand il crée son compte avec ton lien, valide son courriel '
                      'et se connecte. Un seul compte récompensé par appareil.'),
                  const Text(
                      'Bonus : $creditsBonusService crédits de plus s’il reçoit '
                      'un service d’un technicien dans ses $joursBonus premiers jours.'),
                  Text('Invitations réussies : $invites sur $maxInvitations'),
                  if (invites < maxInvitations) ...[
                    const SizedBox(height: 8),
                    SelectableText(lien),
                    FilledButton.icon(
                      icon: const Icon(Icons.copy),
                      label: const Text('Copier mon lien d’invitation'),
                      onPressed: () async {
                        final messages = ScaffoldMessenger.of(context);
                        await Clipboard.setData(ClipboardData(
                            text:
                                'Essaie RépareToi pour régler tes problèmes d’ordinateur : $lien'));
                        messages.showSnackBar(const SnackBar(
                            content: Text('Lien copié. Envoie-le à un ami !')));
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text('Avec tes crédits',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  for (final t in tarifsCredits.entries)
                    Text('• ${t.key} : ${t.value} crédits'),
                  const Text('Temps supplémentaire : selon le technicien.'),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: solde <= 0
                        ? null
                        : () => aller(
                            context, const Contact('Aide avec mes crédits')),
                    child: const Text('Demander un technicien'),
                  ),
                  const Text(
                      'Les crédits n’expirent pas et ne sont pas transférables. '
                      'Aide selon les techniciens disponibles. Question sur un achat '
                      'ou un remboursement : $courriel.',
                      style: TextStyle(fontSize: 12)),
                  ...historiqueCredits(c),
                ]),
          ),
        );
      },
    );
  }
}

// Vue du technicien : voir le solde et retirer les crédits utilisés.
class CreditsEquipe extends StatefulWidget {
  final String uid;
  const CreditsEquipe(this.uid, {super.key});
  @override
  State<CreditsEquipe> createState() => _CreditsEquipeState();
}

class _CreditsEquipeState extends State<CreditsEquipe> {
  late final flux = base('credits/${widget.uid}').onValue;
  bool enCours = false;

  Future<void> changer(int montant, String motif) async {
    final messages = ScaffoldMessenger.of(context);
    final oui = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Confirmer'),
        content: Text('$motif : $montant crédits ?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirmer')),
        ],
      ),
    );
    if (oui != true || !mounted) return;
    setState(() => enCours = true);
    try {
      final d = DateTime.now();
      final id = base('credits/${widget.uid}/historique').push().key;
      await base('credits/${widget.uid}').update({
        'solde': ServerValue.increment(montant),
        'historique/$id': {
          'montant': montant,
          'motif': motif,
          'date': '${d.day}/${d.month}/${d.year}',
          'par': FirebaseAuth.instance.currentUser?.uid,
        },
      });
    } catch (_) {
      messages.showSnackBar(const SnackBar(
          content: Text('Impossible : solde insuffisant ou accès refusé.')));
    }
    if (mounted) setState(() => enCours = false);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: flux,
        builder: (context, snap) {
          if (snap.hasError) return const Text('Crédits : accès refusé.');
          if (!snap.hasData) return const LinearProgressIndicator();
          final c = snap.data!.snapshot;
          final solde = (c.child('solde').value as num?)?.toInt() ?? 0;
          final invites = (c.child('invites').value as num?)?.toInt() ?? 0;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Crédits : $solde  (invitations : $invites)',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    for (final t in tarifsCredits.entries)
                      OutlinedButton(
                        onPressed: enCours || solde < t.value
                            ? null
                            : () => changer(-t.value, t.key),
                        child: Text('Utiliser ${t.value} : ${t.key}'),
                      ),
                    BoutonBonus(widget.uid),
                    TextButton(
                      onPressed: enCours
                          ? null
                          : () => changer(10, 'Ajout par l’équipe'),
                      child: const Text('Ajouter 10 crédits'),
                    ),
                    ...historiqueCredits(c),
                  ]),
            ),
          );
        },
      );
}

// Retourne la personne à récompenser, ou null si le bonus ne s’applique pas.
Future<String?> parrainAdmissible(String filleul) async {
  try {
    if ((await base('bonus/$filleul').get()).exists) return null;
    final date = (await base('filleulsDate/$filleul').get()).value as num?;
    if (date == null) return null;
    final age = DateTime.now().millisecondsSinceEpoch - date.toInt();
    if (age > joursBonus * 24 * 60 * 60 * 1000) return null;
    return (await base('filleuls/$filleul').get()).value as String?;
  } catch (_) {
    return null;
  }
}

// Demande au technicien de confirmer avant de donner le bonus (une seule fois).
Future<bool> proposerBonus(BuildContext context, String filleul) async {
  final parrain = await parrainAdmissible(filleul);
  if (parrain == null || !context.mounted) return false;
  final messages = ScaffoldMessenger.of(context);
  final oui = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Bonus d’invitation'),
      content: const Text(
          'Ce client a été invité depuis moins de $joursBonus jours. '
          'As-tu vraiment rendu un service ? La personne qui l’a invité '
          'recevra $creditsBonusService crédits.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Non')),
        FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Oui, service rendu')),
      ],
    ),
  );
  if (oui != true) return false;
  try {
    final d = DateTime.now();
    final id = base('credits/$parrain/historique').push().key;
    await FirebaseDatabase.instance.ref().update({
      'bonus/$filleul': true,
      'credits/$parrain/solde': ServerValue.increment(creditsBonusService),
      'credits/$parrain/historique/$id': {
        'montant': creditsBonusService,
        'motif': 'Bonus d’invitation',
        'date': '${d.day}/${d.month}/${d.year}',
        'par': FirebaseAuth.instance.currentUser?.uid,
      },
    });
    messages.showSnackBar(
        const SnackBar(content: Text('Bonus ajouté à la personne qui invite.')));
    return true;
  } catch (_) {
    messages.showSnackBar(
        const SnackBar(content: Text('Le bonus n’a pas pu être ajouté.')));
    return false;
  }
}

// Pour un service rendu sans demande à terminer (ex. clavardage).
class BoutonBonus extends StatefulWidget {
  final String filleul;
  const BoutonBonus(this.filleul, {super.key});
  @override
  State<BoutonBonus> createState() => _BoutonBonusState();
}

class _BoutonBonusState extends State<BoutonBonus> {
  late Future<String?> parrain = parrainAdmissible(widget.filleul);

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
        future: parrain,
        builder: (context, snap) {
          if (snap.data == null) return const SizedBox.shrink();
          return FilledButton.tonal(
            onPressed: () async {
              if (await proposerBonus(context, widget.filleul) && mounted) {
                setState(() => parrain = Future.value(null));
              }
            },
            child: const Text('Service rendu : bonus à la personne qui invite'),
          );
        },
      );
}

// Admin : ajouter (ou retirer) des crédits à n’importe quel utilisateur.
class GererCredits extends StatefulWidget {
  const GererCredits({super.key});
  @override
  State<GererCredits> createState() => _GererCreditsState();
}

class _GererCreditsState extends State<GererCredits> {
  late final flux = base('users').onValue;
  String cherche = '';

  @override
  Widget build(BuildContext context) => Page('Crédits', [
        TextField(
          decoration: const InputDecoration(
              labelText: 'Chercher par nom ou courriel',
              prefixIcon: Icon(Icons.search)),
          onChanged: (v) => setState(() => cherche = v.trim().toLowerCase()),
        ),
        StreamBuilder(
          stream: flux,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste = snap.data!.snapshot.children
                .where((d) =>
                    '${d.child('nom').value} ${d.child('email').value}'
                        .toLowerCase()
                        .contains(cherche))
                .toList();
            if (liste.isEmpty) return const Text('Aucun utilisateur trouvé.');
            return Column(children: [
              for (final d in liste)
                Card(
                  key: ValueKey(d.key),
                  child: ListTile(
                    title: Text('${d.child('nom').value}'),
                    subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${d.child('email').value}'),
                          SoldeCredits(d.key!),
                        ]),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        tooltip: 'Retirer des crédits',
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => ajusterCredits(
                            context, d.key!, '${d.child('nom').value}', -1),
                      ),
                      IconButton(
                        tooltip: 'Ajouter des crédits',
                        icon: const Icon(Icons.add_circle),
                        onPressed: () => ajusterCredits(
                            context, d.key!, '${d.child('nom').value}', 1),
                      ),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

class SoldeCredits extends StatefulWidget {
  final String uid;
  const SoldeCredits(this.uid, {super.key});
  @override
  State<SoldeCredits> createState() => _SoldeCreditsState();
}

class _SoldeCreditsState extends State<SoldeCredits> {
  late final flux = base('credits/${widget.uid}/solde').onValue;

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: flux,
        builder: (context, snap) => Text(
            snap.hasData
                ? '${snap.data!.snapshot.value ?? 0} crédits'
                : '…',
            style: const TextStyle(fontWeight: FontWeight.bold)),
      );
}

const serviceAchat = 'Achat de crédits';
// Forfaits en vente : crédits -> prix en dollars.
const forfaitsDefaut = <int, int>{10: 5, 30: 15, 60: 50};

Future<bool> estUnClient() async {
  final uid = monUid();
  if (uid == null) return false;
  try {
    if ((await base('admins/$uid').get()).value == true) return false;
    return (await base('users/$uid/role').get()).value != 'tech';
  } catch (_) {
    return false;
  }
}

// Le client demande des crédits ; l’admin les ajoute après entente du prix.
class AjouterCredits extends StatefulWidget {
  const AjouterCredits({super.key});
  @override
  State<AjouterCredits> createState() => _AjouterCreditsState();
}

class _AjouterCreditsState extends State<AjouterCredits> {
  late final Future<bool> client = estUnClient();
  bool enCours = false, envoye = false;

  Future<void> demander() async {
    final messages = ScaffoldMessenger.of(context);
    final combien = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Combien de crédits ?'),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
                'Prix plus taxes, s’il y a lieu. L’équipe t’envoie les '
                'instructions de paiement et ajoute les crédits dès réception.'),
          ),
          for (final f in forfaitsCredits.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, f.key),
              child: Text('${f.key} crédits : ${f.value} \$',
                  style: const TextStyle(fontSize: 18)),
            ),
        ],
      ),
    );
    if (combien == null || !mounted) return;
    setState(() => enCours = true);
    var ok = false;
    try {
      final u = FirebaseAuth.instance.currentUser!;
      final nom = (await base('users/${u.uid}/nom').get()).value;
      ok = await sauverDemande(
          serviceAchat, 'Je voudrais acheter $combien crédits (${forfaitsCredits[combien]} \$).', {
        'nom': '${nom ?? u.email ?? 'Client'}',
        'contact': 'Courriel : ${u.email ?? ''}',
        'type': 'à distance',
        'moyen': 'Courriel',
        'solutions': '',
      });
    } catch (_) {}
    messages.showSnackBar(SnackBar(
        content: Text(ok
            ? 'Demande envoyée. L’équipe va te contacter pour le paiement.'
            : 'La demande n’a pas été envoyée. Écris à $courriel.')));
    if (mounted) {
      setState(() {
        enCours = false;
        envoye = ok;
      });
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: client,
        builder: (context, snap) {
          if (snap.data != true) return const SizedBox.shrink();
          return FilledButton.icon(
            icon: const Icon(Icons.add_card),
            label: Text(envoye ? 'Demande envoyée ✔' : 'Ajouter des crédits'),
            onPressed: enCours || envoye ? null : demander,
          );
        },
      );
}

Future<void> ajusterCredits(
    BuildContext context, String uid, String nom, int signe) async {
  final montant = TextEditingController(text: '10');
  final motif = TextEditingController();
  final messages = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(
          '${signe > 0 ? 'Ajouter des crédits à' : 'Retirer des crédits à'} $nom'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: montant,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Nombre de crédits')),
          TextField(
              controller: motif,
              maxLength: 80,
              decoration: const InputDecoration(
                  labelText: 'Raison (visible par le client)')),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annuler')),
        FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirmer')),
      ],
    ),
  );
  final n = int.tryParse(montant.text.trim()) ?? 0;
  final raison = motif.text.trim();
  if (ok != true) return;
  if (n < 1 || n > 1000) {
    messages.showSnackBar(const SnackBar(
        content: Text('Écris un nombre entre 1 et 1000.')));
    return;
  }
  try {
    final d = DateTime.now();
    final id = base('credits/$uid/historique').push().key;
    await base('credits/$uid').update({
      'solde': ServerValue.increment(n * signe),
      'historique/$id': {
        'montant': n * signe,
        'motif': raison.isNotEmpty
            ? raison
            : (signe > 0 ? 'Ajout par l’équipe' : 'Retrait par l’équipe'),
        'date': '${d.day}/${d.month}/${d.year}',
        'par': FirebaseAuth.instance.currentUser?.uid,
      },
    });
    messages.showSnackBar(SnackBar(content: Text('Fait pour $nom ✔')));
  } catch (_) {
    messages.showSnackBar(const SnackBar(
        content: Text('Impossible : solde insuffisant ou accès refusé.')));
  }
}

// Solde du client, affiché à côté du logo dans l’accueil.
class PastilleCredits extends StatelessWidget {
  const PastilleCredits({super.key});

  @override
  Widget build(BuildContext context) => SiTech(
      child: Builder(builder: contenuTech));

  Widget contenuTech(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final uid = monUid();
        if (uid == null) return const SizedBox.shrink();
        return FutureBuilder<bool>(
          key: ValueKey('client $uid'),
          future: estUnClient(),
          builder: (context, client) {
            if (client.data != true) return const SizedBox.shrink();
            return StreamBuilder(
              key: ValueKey('solde $uid'),
              stream: base('credits/$uid/solde').onValue,
              builder: (context, snap) {
                if (!snap.hasData) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.toll, size: 18),
                    label:
                        Text('${snap.data!.snapshot.value ?? 0} crédits'),
                    onPressed: () => aller(context, const MonDossier()),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

// Don volontaire pour soutenir les guides gratuits.
class AppuyerRepareToi extends StatelessWidget {
  const AppuyerRepareToi({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.favorite, color: Colors.pinkAccent),
          label: const Text('Appuyer les guides gratuits'),
          onPressed: () => showDialog(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Appuyer RépareToi'),
              content: const SelectableText(
                  'Ton don sert à créer et à mettre à jour les guides '
                  'gratuits de RépareToi. C’est volontaire et aucun reçu '
                  'd’impôt n’est remis.\n\n'
                  'Écris-nous à $courriel pour savoir comment donner.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Fermer')),
              ],
            ),
          ),
        ),
      );
}

// Membre = personne connectée avec un compte (pas un visiteur anonyme).
bool estMembre() =>
    !firebaseOk ||
    (FirebaseAuth.instance.currentUser != null &&
        !FirebaseAuth.instance.currentUser!.isAnonymous);

class SelonMembre extends StatelessWidget {
  final Widget Function(bool membre) construire;
  const SelonMembre(this.construire, {super.key});
  @override
  Widget build(BuildContext context) => firebaseOk
      ? StreamBuilder(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, _) => construire(estMembre()),
        )
      : construire(true);
}

class TuilesAccueil extends StatelessWidget {
  const TuilesAccueil({super.key});
  @override
  Widget build(BuildContext context) => SelonMembre((membre) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CarteLogiciel(),
            const SizedBox(height: 12),
            grille([
              const Tuile('J’ai un problème', Icons.build),
              const Tuile('Outils', Icons.handyman),
              const Tuile('Apprendre', Icons.lightbulb),
              const Tuile('Protéger vos données', Icons.shield),
              const Tuile('Comment ça marche ?', Icons.map,
                  page: CommentCaMarche()),
              const Tuile('Demander une solution', Icons.help_center,
                  page: DemanderSolution()),
              if (firebaseOk)
                const Tuile('Nos techniciens', Icons.groups,
                    page: NosTechniciens()),
              if (membre)
                const Tuile('Demander de l’aide', Icons.support_agent),
            ]),
            if (!membre) ...[
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.lock_open),
                  title: const Text(
                      'Pour avoir plus d’options et d’information, inscris-toi gratuitement.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => aller(context, const Compte()),
                ),
              ),
            ],
          ]));
}

// ---------- Le logiciel RépareToi à télécharger ----------
// Le fichier est mis à jour sur GitHub à chaque nouvelle version du logiciel.
const lienInstallateur =
    'https://github.com/ertmatik-dev/reparetoi/raw/main/windows/Installer-RepareToi.exe';

class CarteLogiciel extends StatelessWidget {
  const CarteLogiciel({super.key});
  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: const Icon(Icons.download_for_offline, size: 36),
          title: const Text('Télécharger le logiciel RépareToi',
              style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: const Text('Gratuit, pour Windows 10 et 11 (version bêta)'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => aller(context, const LogicielRepareToi()),
        ),
      );
}

class LogicielRepareToi extends StatelessWidget {
  const LogicielRepareToi({super.key});

  Widget titre(String texte) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 6),
        child: Text(texte,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final windows = defaultTargetPlatform == TargetPlatform.windows;
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    final linux = defaultTargetPlatform == TargetPlatform.linux;
    return Page('Logiciel RépareToi', [
      const Text(
          'Vérifie la santé de ton ordinateur, trouve des pilotes, consulte les solutions et garde le contact avec RépareToi.',
          textAlign: TextAlign.center),
      const SizedBox(height: 14),
      if (!windows)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(mac
                ? 'Le logiciel est offert pour Windows seulement. Sur Mac, installe le site comme une application : dans Chrome ou Edge, clique sur l’icône d’installation dans la barre d’adresse ; dans Safari, menu Fichier, puis « Ajouter au Dock ».'
                : linux
                    ? 'Le logiciel est offert pour Windows seulement. Sous Linux, installe le site comme une application : dans Chrome ou Edge, clique sur l’icône d’installation dans la barre d’adresse.'
                    : 'Le logiciel s’installe sur un ordinateur Windows 10 ou 11. Ouvre cette page depuis cet ordinateur.'),
          ),
        ),
      const SizedBox(height: 8),
      FilledButton.icon(
        icon: const Icon(Icons.download),
        label: Text(windows
            ? 'Télécharger pour Windows'
            : 'Télécharger le fichier Windows'),
        onPressed: () => ouvrirLien(context, lienInstallateur),
      ),
      titre('Installation'),
      const Text('1. Ouvre le fichier Installer-RepareToi.exe.\n'
          '2. Le logiciel est récent et n’est pas encore signé : Windows peut afficher « Windows a protégé votre ordinateur ». Si tu as téléchargé le fichier à partir de cette page, clique sur « Informations complémentaires », puis « Exécuter quand même ».\n'
          '3. Suis l’installation. Les mises à jour te seront ensuite proposées dans le logiciel.'),
      titre('Bon à savoir'),
      const Text(
          '• Version bêta : certaines fonctions sont encore à l’essai. Sauvegarde tes fichiers avant une réparation.\n'
          '• Pour le désinstaller : Paramètres de Windows, puis Applications.\n'
          '• Ton antivirus demeure activé : ne le désactive pas pour installer le logiciel.'),
      TextButton(
          onPressed: () => aller(context, const Confidentialite()),
          child: const Text('Politique de confidentialité')),
    ]);
  }
}

class Membres extends StatelessWidget {
  final Widget Function() page;
  const Membres(this.page, {super.key});
  @override
  Widget build(BuildContext context) => SelonMembre((membre) => membre
      ? page()
      : Page('Réservé aux membres', [
          const Icon(Icons.lock, size: 64),
          const SizedBox(height: 12),
          const Text(
              'Cette option est offerte aux personnes inscrites. '
              'La création d’un compte est gratuite.',
              textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: () => aller(context, const Compte()),
              child: const Text('Me connecter ou créer un compte')),
        ]));
}

// ---------- Invitations de l’équipe ----------
// Technicien : lien simple, sans crédit. Admin : avec ou sans crédits-cadeaux.
class InviterEquipe extends StatefulWidget {
  final bool admin;
  const InviterEquipe({this.admin = false, super.key});
  @override
  State<InviterEquipe> createState() => _InviterEquipeState();
}

class _InviterEquipeState extends State<InviterEquipe> {
  int cadeau = 0;
  String lien = '';
  bool enCours = false;

  Future<void> creer() async {
    final messages = ScaffoldMessenger.of(context);
    setState(() => enCours = true);
    try {
      var nouveau = Uri.base.origin;
      if (widget.admin && cadeau > 0) {
        // Chaque lien avec crédits ne sert qu’une seule fois.
        final alea = Random.secure();
        const lettres = 'abcdefghjkmnpqrstuvwxyz23456789';
        final code = List.generate(
            20, (_) => lettres[alea.nextInt(lettres.length)]).join();
        await base('invitations/$code').set({
          'credits': cadeau,
          'date': ServerValue.timestamp,
        });
        nouveau = '$nouveau/?cadeau=$code';
      }
      await Clipboard.setData(ClipboardData(
          text: 'Essaie RépareToi pour régler tes problèmes d’ordinateur : $nouveau'));
      if (mounted) setState(() => lien = nouveau);
      messages.showSnackBar(
          const SnackBar(content: Text('Lien copié. Envoie-le !')));
    } catch (_) {
      messages.showSnackBar(const SnackBar(
          content: Text('Impossible de créer ou copier le lien.')));
    }
    if (mounted) setState(() => enCours = false);
  }

  @override
  Widget build(BuildContext context) => Page('Inviter quelqu’un', [
        if (widget.admin) ...[
          const Text('Crédits offerts à la personne invitée'),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Aucun')),
              ButtonSegment(value: 10, label: Text('10')),
              ButtonSegment(value: 30, label: Text('30')),
              ButtonSegment(value: 60, label: Text('60')),
            ],
            selected: {cadeau},
            onSelectionChanged: (v) => setState(() {
              cadeau = v.first;
              lien = '';
            }),
          ),
          if (cadeau > 0)
            const Text('Ce lien ne fonctionne qu’une fois : crée un lien par personne.'),
        ] else
          const Text('Ce lien ne donne aucun crédit.'),
        const SizedBox(height: 12),
        FilledButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Copier un lien d’invitation'),
          onPressed: enCours ? null : creer,
        ),
        if (lien.isNotEmpty) SelectableText(lien),
      ]);
}

Future<void> noterCadeau() async {
  try {
    final code = Uri.base.queryParameters['cadeau'];
    if (code == null || !RegExp(r'^[a-z0-9]{20}$').hasMatch(code)) return;
    await (await SharedPreferences.getInstance()).setString('cadeau', code);
  } catch (_) {}
}

// Ajoute les crédits-cadeaux à la première connexion de la personne invitée.
Future<void> reclamerCadeau() async {
  try {
    final p = await SharedPreferences.getInstance();
    final code = p.getString('cadeau');
    final u = FirebaseAuth.instance.currentUser;
    if (code == null || u == null || u.isAnonymous) return;
    final invitation = await base('invitations/$code').get();
    final n = (invitation.child('credits').value as num?)?.toInt();
    if (n != null &&
        !invitation.child('utilisePar').exists &&
        !(await base('cadeaux/${u.uid}').get()).exists) {
      await FirebaseDatabase.instance.ref().update({
        'cadeaux/${u.uid}': code,
        'invitations/$code/utilisePar': u.uid,
        'credits/${u.uid}/solde': ServerValue.increment(n),
      });
    }
    await p.remove('cadeau');
  } catch (_) {
    // On réessaiera à la prochaine visite.
  }
}

// ---------- Contenu modifiable par l’admin ----------
Map contenuSite = {};
final versionContenu = ValueNotifier<int>(0);

// Interrupteur « Service de techniciens » (panneau admin). Éteint par défaut.
final serviceTech = ValueNotifier<bool>(false);

// Affiche « child » seulement quand le service de techniciens est allumé.
class SiTech extends StatelessWidget {
  final Widget child, sinon;
  const SiTech(
      {super.key, required this.child, this.sinon = const SizedBox.shrink()});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
      valueListenable: serviceTech,
      builder: (context, actif, _) => actif ? child : sinon);
}

// Page montrée à la place d’une page de technicien quand le service est éteint.
class PasEncore extends StatelessWidget {
  const PasEncore({super.key});
  @override
  Widget build(BuildContext context) => Page('Bientôt disponible', [
        const Text(
            'Le service de techniciens n’est pas encore offert. Les solutions, les outils et les conseils sont gratuits.',
            textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton.icon(
            icon: const Icon(Icons.help_center),
            label: const Text('Demander une solution (gratuit)'),
            onPressed: () => aller(context, const DemanderSolution())),
        TextButton(
            onPressed: () => aller(context, const Joindre()),
            child: const Text('Nous joindre')),
      ]);
}

class InterrupteurTech extends StatelessWidget {
  const InterrupteurTech({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
      valueListenable: serviceTech,
      builder: (context, actif, _) => Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.support_agent),
              title: const Text('Service de techniciens'),
              subtitle: Text(actif
                  ? 'Allumé : les visiteurs peuvent demander un technicien.'
                  : 'Éteint : les demandes, fiches, crédits et factures sont cachés aux visiteurs.'),
              value: actif,
              onChanged: (v) async {
                try {
                  await base('contenu/serviceTech').set(v);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Le changement n’a pas été enregistré.')));
                  }
                }
              },
            ),
          ));
}

const joindreDefaut = 'RépareToi, une production de RSL Informatique\n'
    'Informatique commerciale et résidentielle\n'
    'Service sur rendez-vous : support à distance, installation sur place et formation.\n\n'
    'Courriel : $courriel\n'
    'Territoire : $territoire\n'
    'Délai de réponse : $delai';

String texteSite(String nom) {
  final t = (contenuSite['textes'] as Map?)?[nom];
  return t is String ? t.trim() : '';
}

// Firebase refuse certains caractères (comme /) dans les noms.
String cleContenu(String categorie) =>
    categorie.replaceAll(RegExp(r'[.#$\[\]/]'), '_');

List<String> get categories =>
    [...solutions.keys, 'Trucs et astuces', 'Top 10 Windows'];

List<Solution> fichesDefaut(String categorie) => switch (categorie) {
      'Trucs et astuces' => astuces,
      'Top 10 Windows' => topWindows,
      _ => solutions[categorie] ?? const <Solution>[],
    };

bool estModifiee(String categorie) =>
    (contenuSite['solutions'] as Map?)?[cleContenu(categorie)] != null;

// Toutes les fiches d’une catégorie, avec l’état « masquée ».
List<Map<String, Object>> fichesAdmin(String categorie) {
  final m = (contenuSite['solutions'] as Map?)?[cleContenu(categorie)];
  if (m is Map) {
    return [
      for (final f in (m['liste'] as List?) ?? const [])
        if (f is Map)
          {
            'titre': '${f['titre'] ?? ''}',
            'texte': '${f['texte'] ?? ''}',
            'lien': '${f['lien'] ?? ''}',
            'masque': f['masque'] == true,
          },
    ];
  }
  return [
    for (final x in fichesDefaut(categorie))
      {
        'titre': x.titre,
        'texte': x.texte,
        'lien': x.lien ?? '',
        'masque': false,
      },
  ];
}

// Les fiches visibles par le public.
List<Solution> fiches(String categorie) => [
      for (final f in fichesAdmin(categorie))
        if (f['masque'] != true)
          Solution(f['titre'] as String, f['texte'] as String,
              (f['lien'] as String).isEmpty ? null : f['lien'] as String),
    ];

int nombreSite(String groupe, String nom, int defaut) {
  final v = ((contenuSite['prix'] as Map?)?[groupe] as Map?)?[nom];
  return v is num ? v.toInt() : defaut;
}

Map<String, int> get tarifsCredits => {
      for (final (i, e) in tarifsDefaut.entries.indexed)
        e.key: nombreSite('tarifs', 't$i', e.value),
    };

Map<int, int> get forfaitsCredits => {
      for (final e in forfaitsDefaut.entries)
        e.key: nombreSite('forfaits', 'f${e.key}', e.value),
    };

Future<bool> publier(BuildContext context, String chemin, Object? valeur) async {
  final messages = ScaffoldMessenger.of(context);
  try {
    await base('contenu/$chemin').set(valeur);
    messages.showSnackBar(
        const SnackBar(content: Text('Enregistré. Le site est à jour ✔')));
    return true;
  } catch (_) {
    messages.showSnackBar(const SnackBar(
        content: Text(
            'Pas enregistré. Vérifie ta connexion et les règles Firebase.')));
    return false;
  }
}

Future<bool> confirmer(BuildContext context, String question) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(question),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Oui')),
        ],
      ),
    ) ==
    true;

class GererContenu extends StatelessWidget {
  const GererContenu({super.key});
  @override
  Widget build(BuildContext context) => Page('Gérer le contenu', [
        const Text('Problèmes et solutions',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        for (final c in categories)
          option(context, Icons.build, c, GererFiches(c)),
        const Divider(height: 32),
        option(context, Icons.info, 'Texte « Qui sommes-nous ? »',
            const GererTexte('qui', 'Qui sommes-nous ?')),
        option(context, Icons.mail, 'Texte « Nous joindre »',
            const GererTexte('joindre', 'Nous joindre')),
        option(context, Icons.attach_money, 'Prix et crédits',
            const GererPrix()),
      ]);
}

class GererFiches extends StatelessWidget {
  final String categorie;
  const GererFiches(this.categorie, {super.key});

  Future<bool> sauver(BuildContext context, List<Map<String, Object>> liste) =>
      publier(context, 'solutions/${cleContenu(categorie)}',
          {'modifie': true, 'liste': liste});

  Future<void> editer(BuildContext context, int? i) async {
    final liste = fichesAdmin(categorie);
    final fiche = await Navigator.push<Map<String, Object>>(
        context,
        MaterialPageRoute(
            builder: (_) => EditerFiche(i == null ? null : liste[i])));
    if (fiche == null || !context.mounted) return;
    if (i == null) {
      liste.add(fiche);
    } else {
      liste[i] = fiche;
    }
    await sauver(context, liste);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: versionContenu,
      builder: (context, _, __) {
        final liste = fichesAdmin(categorie);
        return Page(categorie, [
          FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Ajouter une fiche'),
              onPressed: () => editer(context, null)),
          for (var i = 0; i < liste.length; i++)
            Card(
              child: ListTile(
                title: Text(liste[i]['titre'] as String),
                subtitle: liste[i]['masque'] == true
                    ? const Text('Masquée (le public ne la voit pas)')
                    : null,
                onTap: () => editer(context, i),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) async {
                    final l = fichesAdmin(categorie);
                    if (v == 'modifier') return editer(context, i);
                    if (v == 'supprimer') {
                      if (!await confirmer(context, 'Supprimer cette fiche ?')) {
                        return;
                      }
                      l.removeAt(i);
                    } else if (v == 'masquer') {
                      l[i]['masque'] = l[i]['masque'] != true;
                    } else if (v == 'monter') {
                      l.insert(i - 1, l.removeAt(i));
                    }
                    if (context.mounted) await sauver(context, l);
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                        value: 'modifier', child: Text('Modifier')),
                    PopupMenuItem(
                        value: 'masquer',
                        child: Text(liste[i]['masque'] == true
                            ? 'Afficher'
                            : 'Masquer')),
                    if (i > 0)
                      const PopupMenuItem(
                          value: 'monter', child: Text('Monter')),
                    const PopupMenuItem(
                        value: 'supprimer', child: Text('Supprimer')),
                  ],
                ),
              ),
            ),
          if (estModifiee(categorie))
            TextButton(
              onPressed: () async {
                if (await confirmer(context,
                        'Remettre les fiches d’origine ? Tes changements de cette section seront effacés.') &&
                    context.mounted) {
                  await publier(
                      context, 'solutions/${cleContenu(categorie)}', null);
                }
              },
              child: const Text('Remettre les fiches d’origine'),
            ),
        ]);
      });
}

class EditerFiche extends StatefulWidget {
  final Map<String, Object>? fiche;
  const EditerFiche(this.fiche, {super.key});
  @override
  State<EditerFiche> createState() => _EditerFicheState();
}

class _EditerFicheState extends State<EditerFiche> {
  late final titre =
      TextEditingController(text: widget.fiche?['titre'] as String? ?? '');
  late final texte =
      TextEditingController(text: widget.fiche?['texte'] as String? ?? '');
  late final lien =
      TextEditingController(text: widget.fiche?['lien'] as String? ?? '');
  String erreur = '';

  @override
  void dispose() {
    titre.dispose();
    texte.dispose();
    lien.dispose();
    super.dispose();
  }

  void garder() {
    final l = lien.text.trim();
    if (titre.text.trim().isEmpty || texte.text.trim().isEmpty) {
      setState(() => erreur = 'Le titre et les étapes sont obligatoires.');
    } else if (l.isNotEmpty && !l.startsWith('https://')) {
      setState(() => erreur = 'Le lien doit commencer par https://');
    } else {
      Navigator.pop(context, <String, Object>{
        'titre': titre.text.trim(),
        'texte': texte.text.trim(),
        'lien': l,
        'masque': widget.fiche?['masque'] == true,
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      Page(widget.fiche == null ? 'Nouvelle fiche' : 'Modifier la fiche', [
        TextField(
            controller: titre,
            decoration: const InputDecoration(labelText: 'Titre')),
        TextField(
            controller: texte,
            minLines: 6,
            maxLines: null,
            decoration: const InputDecoration(
                labelText: 'Étapes (une par ligne)')),
        TextField(
            controller: lien,
            decoration: const InputDecoration(
                labelText: 'Lien (facultatif, https://…)')),
        if (erreur.isNotEmpty)
          Text(erreur, style: const TextStyle(color: Colors.deepOrange)),
        const SizedBox(height: 12),
        FilledButton(onPressed: garder, child: const Text('Enregistrer')),
      ]);
}

class GererTexte extends StatefulWidget {
  final String nom, titre;
  const GererTexte(this.nom, this.titre, {super.key});
  @override
  State<GererTexte> createState() => _GererTexteState();
}

class _GererTexteState extends State<GererTexte> {
  late final champ = TextEditingController(
      text: texteSite(widget.nom).isNotEmpty
          ? texteSite(widget.nom)
          : widget.nom == 'joindre'
              ? joindreDefaut
              : 'Chez RépareToi, nous pensons que tu peux régler toi-même tes problèmes informatiques de base, sans payer.\n\n'
                  'Répare toi-même : des solutions simples, étape par étape, et gratuites.\n'
                  'Apprends et évolue : chaque problème réglé t’aide à mieux comprendre tes appareils.\n'
                  'Un technicien quand ça se complique : il est là pour les problèmes avancés.\n\n'
                  'Ici, tu paies pour faire régler un vrai problème, pas pour un simple conseil.\n\n'
                  'RépareToi est une production de RSL Informatique.');

  @override
  void dispose() {
    champ.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Page(widget.titre, [
        TextField(
            controller: champ,
            minLines: 10,
            maxLines: null,
            decoration: const InputDecoration(labelText: 'Texte affiché')),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: () => publier(
                context, 'textes/${widget.nom}', champ.text.trim()),
            child: const Text('Enregistrer')),
        TextButton(
            onPressed: () async {
              final nav = Navigator.of(context);
              if (await publier(context, 'textes/${widget.nom}', null)) {
                nav.pop();
              }
            },
            child: const Text('Remettre le texte d’origine')),
      ]);
}

class GererPrix extends StatefulWidget {
  const GererPrix({super.key});
  @override
  State<GererPrix> createState() => _GererPrixState();
}

class _GererPrixState extends State<GererPrix> {
  late final prix = {
    for (final e in forfaitsCredits.entries)
      e.key: TextEditingController(text: '${e.value}'),
  };
  late final couts = [
    for (final e in tarifsCredits.entries)
      TextEditingController(text: '${e.value}'),
  ];
  String erreur = '';

  @override
  void dispose() {
    for (final c in [...prix.values, ...couts]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> enregistrerPrix() async {
    final tous = [...prix.values, ...couts]
        .map((c) => int.tryParse(c.text.trim()) ?? 0);
    if (tous.any((n) => n < 1 || n > 10000)) {
      setState(() => erreur = 'Écris des nombres entiers plus grands que zéro.');
      return;
    }
    setState(() => erreur = '');
    await publier(context, 'prix', {
      'forfaits': {
        for (final e in prix.entries)
          'f${e.key}': int.parse(e.value.text.trim()),
      },
      'tarifs': {
        for (var i = 0; i < couts.length; i++)
          't$i': int.parse(couts[i].text.trim()),
      },
    });
  }

  Widget nombre(TextEditingController c, String nom) => TextField(
      controller: c,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: nom));

  @override
  Widget build(BuildContext context) => Page('Prix et crédits', [
        const Text('Prix des forfaits (en dollars)',
            style: TextStyle(fontWeight: FontWeight.bold)),
        for (final e in prix.entries)
          nombre(e.value, 'Forfait de ${e.key} crédits'),
        const SizedBox(height: 16),
        const Text('Coût de l’aide (en crédits)',
            style: TextStyle(fontWeight: FontWeight.bold)),
        for (final (i, nom) in tarifsDefaut.keys.indexed)
          nombre(couts[i], nom),
        if (erreur.isNotEmpty)
          Text(erreur, style: const TextStyle(color: Colors.deepOrange)),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: enregistrerPrix, child: const Text('Enregistrer')),
      ]);
}

// ---------- Partage, satisfaction et témoignages ----------
const seuilCompteur = 50; // Le compteur s’affiche à partir de ce nombre.

String messageRegle(String service) {
  final quoi = switch (service) {
    'Internet / Wi-Fi' => 'mon problème d’Internet',
    'Imprimante' => 'mon problème d’imprimante',
    'Ordinateur lent' => 'mon ordinateur lent',
    'Virus / piratage' => 'mon problème de virus',
    _ => 'mon problème informatique',
  };
  return 'J’ai réglé $quoi moi-même avec RépareToi !';
}

Future<void> compterRegle() async {
  try {
    await base('stats/regles').set(ServerValue.increment(1));
  } catch (_) {}
}

// Rien n’est publié sans que la personne le fasse elle-même.
Future<void> proposerPartage(BuildContext context, String message) async {
  var lien = Uri.base.origin;
  final uid = monUid();
  if (uid != null && await estUnClient()) lien = '$lien/?invite=$uid';
  if (!context.mounted) return;
  final messages = ScaffoldMessenger.of(context);
  final texte = '$message $lien';
  await showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Bravo, c’est réglé ! 🎉'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Veux-tu le partager ?'),
          const SizedBox(height: 8),
          SelectableText(texte),
          const SizedBox(height: 8),
          const Text(
              'Pour Facebook : le message est copié, colle-le dans ta publication.',
              style: TextStyle(fontSize: 12)),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Non merci')),
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: texte));
            messages.showSnackBar(
                const SnackBar(content: Text('Message copié ✔')));
            if (c.mounted) Navigator.pop(c);
          },
          child: const Text('Copier le message'),
        ),
        FilledButton.icon(
          icon: const Icon(Icons.facebook),
          label: const Text('Facebook'),
          onPressed: () async {
            Clipboard.setData(ClipboardData(text: texte));
            await launchUrl(
                Uri.parse(
                    'https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(lien)}'),
                mode: LaunchMode.externalApplication);
            if (c.mounted) Navigator.pop(c);
          },
        ),
      ],
    ),
  );
}

// Demande au client si l’intervention du technicien a réglé le problème.
class AlerteSatisfaction extends StatelessWidget {
  const AlerteSatisfaction({super.key});

  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final uid = monUid();
        if (uid == null) return const SizedBox.shrink();
        return StreamBuilder(
          key: ValueKey('demandes $uid'),
          stream: base('demandes/$uid').onValue,
          builder: (context, demandes) => StreamBuilder(
            key: ValueKey('retours $uid'),
            stream: base('retours/$uid').onValue,
            builder: (context, retours) {
              if (!demandes.hasData || !retours.hasData) {
                return const SizedBox.shrink();
              }
              final limite = DateTime.now()
                  .subtract(const Duration(days: 30))
                  .millisecondsSinceEpoch;
              for (final d in demandes.data!.snapshot.children) {
                final fin = (d.child('dateFin').value as num?) ?? 0;
                if (d.child('statut').value != 'Terminée' ||
                    d.child('service').value == serviceAchat ||
                    fin < limite) {
                  continue;
                }
                final r = retours.data!.snapshot.child(d.key!);
                // Déjà répondu, sauf si la demande a été reprise depuis.
                if (r.exists &&
                    fin <= ((r.child('date').value as num?) ?? 0)) {
                  continue;
                }
                final service = '${d.child('service').value}';
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.star, size: 32),
                    title: const Text('Ton problème est-il bien réglé ?'),
                    subtitle: Text(service),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => aller(
                        context, DonnerSatisfaction(uid, d.key!, service)),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        );
      },
    );
  }
}

class DonnerSatisfaction extends StatefulWidget {
  final String uid, demande, service;
  const DonnerSatisfaction(this.uid, this.demande, this.service, {super.key});
  @override
  State<DonnerSatisfaction> createState() => _DonnerSatisfactionState();
}

class _DonnerSatisfactionState extends State<DonnerSatisfaction> {
  final commentaire = TextEditingController();
  final temoignage = TextEditingController();
  final nom = TextEditingController();
  bool? regle;
  int etoiles = 0;
  bool accord = false, envoi = false;
  String erreur = '';

  @override
  void dispose() {
    commentaire.dispose();
    temoignage.dispose();
    nom.dispose();
    super.dispose();
  }

  Future<void> envoyer() async {
    if (regle == null || etoiles == 0) {
      setState(() => erreur = 'Réponds Oui ou Non et choisis des étoiles.');
      return;
    }
    if (accord && regle! && nom.text.trim().isEmpty) {
      setState(() => erreur = 'Écris le nom à afficher.');
      return;
    }
    setState(() {
      envoi = true;
      erreur = '';
    });
    final publie = regle! && accord && temoignage.text.trim().isNotEmpty;
    try {
      await base('retours/${widget.uid}/${widget.demande}').set({
        'regle': regle,
        'etoiles': etoiles,
        'commentaire': commentaire.text.trim(),
        'temoignage': publie ? temoignage.text.trim() : '',
        'nom': publie ? nom.text.trim() : '',
        'accord': publie,
        'service': widget.service,
        'date': ServerValue.timestamp,
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          envoi = false;
          erreur = 'La réponse n’a pas été envoyée. Réessaie.';
        });
      }
      return;
    }
    if (!mounted) return;
    if (regle!) {
      await proposerPartage(context,
          'Un technicien de RépareToi a réglé mon problème informatique !');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Merci. L’équipe va faire un suivi avec toi.')));
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Page('Satisfaction', [
        Text('Demande : ${widget.service}'),
        const Text('Ton problème est-il bien réglé ?',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Wrap(spacing: 8, children: [
          ChoiceChip(
              label: const Text('Oui'),
              selected: regle == true,
              onSelected: (_) => setState(() => regle = true)),
          ChoiceChip(
              label: const Text('Non'),
              selected: regle == false,
              onSelected: (_) => setState(() => regle = false)),
        ]),
        const SizedBox(height: 12),
        const Text('Ta note pour le service'),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              tooltip: '$i sur 5',
              icon: Icon(i <= etoiles ? Icons.star : Icons.star_border,
                  color: Colors.amber, size: 34),
              onPressed: () => setState(() => etoiles = i),
            ),
        ]),
        TextField(
            controller: commentaire,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(
                labelText: regle == false
                    ? 'Qu’est-ce qui ne va pas ?'
                    : 'Commentaire pour l’équipe (privé, facultatif)')),
        if (regle == true) ...[
          TextField(
              controller: temoignage,
              maxLength: 200,
              maxLines: 2,
              decoration: const InputDecoration(
                  labelText: 'Témoignage public (facultatif)')),
          TextField(
              controller: nom,
              maxLength: 50,
              decoration: const InputDecoration(
                  labelText: 'Nom à afficher (ex. Marie, Victoriaville)')),
          CheckboxListTile(
              value: accord,
              onChanged: (v) => setState(() => accord = v ?? false),
              title: const Text(
                  'J’accepte que ce témoignage et ce nom soient affichés sur le site.')),
        ],
        if (erreur.isNotEmpty)
          Text(erreur, style: const TextStyle(color: Colors.deepOrange)),
        FilledButton(
            onPressed: envoi ? null : envoyer, child: const Text('Envoyer')),
      ]);
}

// Équipe : avertit quand un client dit que le problème n’est pas réglé.
class AlerteRetours extends StatelessWidget {
  const AlerteRetours({super.key});

  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, _) {
        final uid = monUid();
        if (uid == null) return const SizedBox.shrink();
        return FutureBuilder(
          key: ValueKey('equipe $uid'),
          future: estEquipe(),
          builder: (context, e) {
            if (e.data != true) return const SizedBox.shrink();
            return StreamBuilder(
              stream: base('retours').onValue,
              builder: (context, snap) {
                if (!snap.hasData) return const SizedBox.shrink();
                var n = 0;
                for (final c in snap.data!.snapshot.children) {
                  n += c.children
                      .where((r) =>
                          r.child('regle').value == false &&
                          r.child('traite').value != true)
                      .length;
                }
                if (n == 0) return const SizedBox.shrink();
                return Card(
                  child: ListTile(
                    leading: Badge(
                        label: Text('$n'),
                        child: const Icon(Icons.warning_amber, size: 32)),
                    title: const Text('Problème non réglé : faire un suivi'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => aller(context, const RetoursClients()),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class RetoursClients extends StatefulWidget {
  const RetoursClients({super.key});
  @override
  State<RetoursClients> createState() => _RetoursClientsState();
}

class _RetoursClientsState extends State<RetoursClients> {
  late final flux = base('retours').onValue;
  late final publies = base('temoignages').onValue;
  late final Future<bool> admin = base('admins/${monUid()}')
      .get()
      .then((v) => v.value == true, onError: (_) => false);

  Future<void> faire(Future<void> Function() action) async {
    final messages = ScaffoldMessenger.of(context);
    try {
      await action();
    } catch (_) {
      messages.showSnackBar(
          const SnackBar(content: Text('Action impossible. Réessaie.')));
    }
  }

  @override
  Widget build(BuildContext context) => Page('Satisfaction des clients', [
        FutureBuilder(
          future: admin,
          builder: (context, a) => StreamBuilder(
            stream: publies,
            builder: (context, pub) => StreamBuilder(
              stream: flux,
              builder: (context, snap) {
                if (snap.hasError) return const Text('Accès refusé.');
                if (!snap.hasData) return const LinearProgressIndicator();
                final liste = [
                  for (final c in snap.data!.snapshot.children)
                    for (final r in c.children) (c.key!, r),
                ];
                if (liste.isEmpty) {
                  return const Text('Aucune réponse pour le moment.');
                }
                num date(DataSnapshot r) =>
                    (r.child('date').value as num?) ?? 0;
                liste.sort((x, y) => date(y.$2).compareTo(date(x.$2)));
                final total = liste.fold<num>(
                    0, (t, x) => t + ((x.$2.child('etoiles').value as num?) ?? 0));
                return Column(children: [
                  Text(
                      'Moyenne : ${(total / liste.length).toStringAsFixed(1)} sur 5 (${liste.length} réponses)',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                  for (final (uid, r) in liste)
                    carte(
                        uid,
                        r,
                        a.data == true,
                        pub.data?.snapshot.child('$uid/${r.key}').exists ??
                            false),
                ]);
              },
            ),
          ),
        ),
      ]);

  Widget carte(String uid, DataSnapshot r, bool estAdmin, bool affiche) {
    final regle = r.child('regle').value == true;
    final traite = r.child('traite').value == true;
    final etoiles = (r.child('etoiles').value as num?)?.toInt() ?? 0;
    final commentaire = '${r.child('commentaire').value ?? ''}';
    final temoignage = '${r.child('temoignage').value ?? ''}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
              '${r.child('service').value} : ${'★' * etoiles}${'☆' * (5 - etoiles)}'),
          Text(
              regle
                  ? 'Problème réglé'
                  : traite
                      ? 'Non réglé (suivi fait)'
                      : 'NON RÉGLÉ',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: regle || traite ? null : Colors.deepOrange)),
          if (commentaire.isNotEmpty) Text(commentaire),
          if (temoignage.isNotEmpty)
            Text('Témoignage : « $temoignage » (${r.child('nom').value})'),
          Wrap(spacing: 8, children: [
            TextButton(
                onPressed: () => aller(context, DossierClient(uid)),
                child: const Text('Voir le client')),
            if (!regle && !traite) ...[
              FilledButton.tonal(
                onPressed: () => faire(() async {
                  await base('demandes/$uid/${r.key}')
                      .update({'statut': 'En cours'});
                  await r.ref.update({'traite': true});
                }),
                child: const Text('Rouvrir la demande'),
              ),
              TextButton(
                onPressed: () =>
                    faire(() => r.ref.update({'traite': true})),
                child: const Text('Suivi fait'),
              ),
            ],
            if (estAdmin && r.child('accord').value == true)
              FilledButton(
                onPressed: () => faire(() {
                  final cible = base('temoignages/$uid/${r.key}');
                  if (affiche) return cible.remove();
                  return base('demandes/$uid/${r.key}/tech').get().then(
                      (tech) => cible.set({
                            'texte': temoignage,
                            'nom': '${r.child('nom').value}',
                            'date': r.child('date').value,
                            'etoiles': r.child('etoiles').value,
                            if (tech.value is String) 'tech': tech.value,
                          }));
                }),
                child: Text(affiche
                    ? 'Retirer de l’accueil'
                    : 'Afficher à l’accueil'),
              ),
          ]),
        ]),
      ),
    );
  }
}

class CompteurRegles extends StatelessWidget {
  const CompteurRegles({super.key});
  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: base('stats/regles').onValue,
      builder: (context, snap) {
        final n = (snap.data?.snapshot.value as num?)?.toInt() ?? 0;
        if (n < seuilCompteur) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text('$n problèmes réglés avec RépareToi 🎉',
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        );
      },
    );
  }
}

// Les trois plus récents témoignages approuvés par l’admin.
class Temoignages extends StatelessWidget {
  const Temoignages({super.key});
  @override
  Widget build(BuildContext context) {
    if (!firebaseOk) return const SizedBox.shrink();
    return StreamBuilder(
      stream: base('temoignages').onValue,
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final liste = [
          for (final c in snap.data!.snapshot.children) ...c.children,
        ];
        if (liste.isEmpty) return const SizedBox.shrink();
        num date(DataSnapshot r) => (r.child('date').value as num?) ?? 0;
        liste.sort((a, b) => date(b).compareTo(date(a)));
        return Column(children: [
          const SizedBox(height: 16),
          const Text('Ils ont été aidés',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          for (final t in liste.take(3))
            Card(
              child: ListTile(
                leading: const Icon(Icons.format_quote),
                title: Text('${t.child('texte').value}'),
                subtitle: Text('${t.child('nom').value}'),
              ),
            ),
        ]);
      },
    );
  }
}

// ---------- Fiches publiques des techniciens ----------
const specialites = [
  'Réseau et Wi-Fi',
  'Virus et sécurité',
  'Imprimante',
  'Ordinateur lent',
  'Installation',
  'Cellulaire et tablette',
  'Formation',
];

const detailsFiche = [
  ('competences', 'Compétences'),
  ('forces', 'Points forts'),
  ('experience', 'Expérience'),
  ('formation', 'Formations et certifications'),
];

List<String> specialitesDe(DataSnapshot d) =>
    valeur(d, 'specialites').split(', ').where((x) => x.isNotEmpty).toList();

// Icône affichée à la place de la photo, selon la spécialité.
const iconesSpecialite = <String, IconData>{
  'Réseau et Wi-Fi': Icons.wifi,
  'Virus et sécurité': Icons.security,
  'Imprimante': Icons.print,
  'Ordinateur lent': Icons.speed,
  'Installation': Icons.settings_input_component,
  'Cellulaire et tablette': Icons.smartphone,
  'Formation': Icons.school,
};

// La première spécialité cochée donne l’icône.
IconData iconeDe(Iterable<String> choisies) => choisies.isEmpty
    ? Icons.engineering
    : iconesSpecialite[choisies.first] ?? Icons.engineering;

Widget photoTech(DataSnapshot d, double taille) {
  Widget vide() => CircleAvatar(
      radius: taille / 2,
      child: Icon(iconeDe(specialitesDe(d)), size: taille / 2));
  final photo = valeur(d, 'photo');
  if (photo.isEmpty) return vide();
  try {
    return ClipOval(
        child: Image.memory(base64Decode(photo),
            width: taille,
            height: taille,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => vide()));
  } catch (_) {
    return vide();
  }
}

// Contenu d’une fiche, pour le public et pour l’approbation.
Widget apercuFiche(DataSnapshot d) => Column(children: [
      photoTech(d, 120),
      const SizedBox(height: 12),
      Text(valeur(d, 'prenom'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      if (valeur(d, 'region').isNotEmpty)
        Text(valeur(d, 'region'), textAlign: TextAlign.center),
      const SizedBox(height: 8),
      Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final x in specialitesDe(d))
              Chip(
                  avatar: Icon(iconesSpecialite[x] ?? Icons.engineering),
                  label: Text(x))
          ]),
      const SizedBox(height: 8),
      Text(valeur(d, 'presentation'), textAlign: TextAlign.center),
      for (final (cle, titre) in detailsFiche)
        if (valeur(d, cle).isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(titre, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(valeur(d, cle), textAlign: TextAlign.center),
        ],
    ]);

class NosTechniciens extends StatefulWidget {
  const NosTechniciens({super.key});
  @override
  State<NosTechniciens> createState() => _NosTechniciensState();
}

class _NosTechniciensState extends State<NosTechniciens> {
  String filtre = '';
  late final flux = base('fichesTechs').onValue;

  @override
  Widget build(BuildContext context) => SiTech(
      sinon: const PasEncore(),
      child: Builder(builder: contenuTech));

  Widget contenuTech(BuildContext context) => Page('Nos techniciens', [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final x in specialites)
            ChoiceChip(
                label: Text(x),
                selected: filtre == x,
                onSelected: (oui) => setState(() => filtre = oui ? x : '')),
        ]),
        const SizedBox(height: 12),
        StreamBuilder(
          stream: flux,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Liste indisponible.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste = snap.data!.snapshot.children
                .where((d) =>
                    filtre.isEmpty || specialitesDe(d).contains(filtre))
                .toList();
            if (liste.isEmpty) {
              return const Text('Aucun technicien à afficher pour le moment.');
            }
            return Column(children: [
              for (final d in liste)
                Card(
                  child: ListTile(
                    leading: photoTech(d, 48),
                    title: Text(valeur(d, 'prenom')),
                    subtitle: Text([
                      valeur(d, 'region'),
                      valeur(d, 'specialites'),
                    ].where((x) => x.isNotEmpty).join('\n')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        aller(context, FicheTechnicien(d.key!)),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

class FicheTechnicien extends StatefulWidget {
  final String uid;
  const FicheTechnicien(this.uid, {super.key});
  @override
  State<FicheTechnicien> createState() => _FicheTechnicienState();
}

class _FicheTechnicienState extends State<FicheTechnicien> {
  late final flux = base('fichesTechs/${widget.uid}').onValue;
  late final avis = base('temoignages').onValue;

  @override
  Widget build(BuildContext context) => SiTech(
      sinon: const PasEncore(),
      child: Builder(builder: contenuTech));

  Widget contenuTech(BuildContext context) => Page('Technicien', [
        StreamBuilder(
          stream: flux,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Fiche indisponible.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final d = snap.data!.snapshot;
            if (!d.exists) {
              return const Text('Cette fiche n’est plus disponible.');
            }
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  apercuFiche(d),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    icon: const Icon(Icons.support_agent),
                    label: const Text('Demander ce technicien'),
                    onPressed: () => aller(
                        context,
                        Formulaire('Question générale',
                            tech: widget.uid, techNom: valeur(d, 'prenom'))),
                  ),
                ]);
          },
        ),
        StreamBuilder(
          stream: avis,
          builder: (context, snap) {
            if (!snap.hasData) return const SizedBox.shrink();
            final liste = [
              for (final c in snap.data!.snapshot.children)
                for (final t in c.children)
                  if (t.child('tech').value == widget.uid) t
            ];
            if (liste.isEmpty) return const SizedBox.shrink();
            return Column(children: [
              const SizedBox(height: 16),
              const Text('Avis de clients',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              for (final t in liste)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.format_quote),
                    title: Text(valeur(t, 'texte')),
                    subtitle: Text(
                        '${valeur(t, 'nom')}${t.child('etoiles').value is num ? ' · ${'★' * (t.child('etoiles').value as num).toInt().clamp(0, 5)}' : ''}'),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

// Le technicien remplit sa fiche ; elle attend l’approbation de l’admin.
class MaFiche extends StatefulWidget {
  const MaFiche({super.key});
  @override
  State<MaFiche> createState() => _MaFicheState();
}

class _MaFicheState extends State<MaFiche> {
  final prenom = TextEditingController();
  final region = TextEditingController();
  final presentation = TextEditingController();
  final details = {
    for (final (cle, _) in detailsFiche) cle: TextEditingController()
  };
  final choix = <String>{};
  final String uid = monUid() ?? '';
  String photo = '', message = '';
  bool pret = false, enAttente = false, visible = false, enCours = false;

  @override
  void initState() {
    super.initState();
    charger();
  }

  @override
  void dispose() {
    for (final c in [prenom, region, presentation, ...details.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> charger() async {
    try {
      final attente = await base('fichesEnAttente/$uid').get();
      final publique = await base('fichesTechs/$uid').get();
      final d = attente.exists ? attente : publique;
      prenom.text = valeur(d, 'prenom');
      region.text = valeur(d, 'region');
      presentation.text = valeur(d, 'presentation');
      for (final e in details.entries) {
        e.value.text = valeur(d, e.key);
      }
      photo = valeur(d, 'photo');
      choix.addAll(specialitesDe(d));
      enAttente = attente.exists;
      visible = publique.exists;
    } catch (_) {
      message = 'La fiche n’a pas pu être lue.';
    }
    if (mounted) setState(() => pret = true);
  }

  Future<void> choisirPhoto() async {
    try {
      final f = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 300,
          maxHeight: 300,
          imageQuality: 80);
      if (f == null) return;
      final octets = await f.readAsBytes();
      if (!mounted) return;
      setState(() {
        if (octets.length > 200000) {
          message = 'Photo trop lourde. Choisis une image plus petite.';
        } else {
          photo = base64Encode(octets);
          message = '';
        }
      });
    } catch (_) {
      if (mounted) setState(() => message = 'La photo n’a pas été lue.');
    }
  }

  Future<void> envoyer() async {
    if (prenom.text.trim().isEmpty) {
      setState(() => message = 'Écris ton prénom.');
      return;
    }
    setState(() => enCours = true);
    try {
      await base('fichesEnAttente/$uid').set({
        'prenom': prenom.text.trim(),
        'region': region.text.trim(),
        'presentation': presentation.text.trim(),
        'specialites': choix.join(', '),
        for (final e in details.entries) e.key: e.value.text.trim(),
        'photo': photo,
        'date': ServerValue.timestamp,
      });
      enAttente = true;
      message = 'Fiche envoyée. Elle sera visible après l’approbation de l’admin.';
    } catch (_) {
      message = 'La fiche n’a pas été envoyée. Réessaie.';
    }
    if (mounted) setState(() => enCours = false);
  }

  Future<void> retirer() async {
    setState(() => enCours = true);
    try {
      await base('fichesEnAttente/$uid').remove();
      await base('fichesTechs/$uid').remove();
      enAttente = false;
      visible = false;
      message = 'Ta fiche a été retirée.';
    } catch (_) {
      message = 'La fiche n’a pas pu être retirée.';
    }
    if (mounted) setState(() => enCours = false);
  }

  Widget champ(TextEditingController c, String titre, int max,
          [int lignes = 1]) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          controller: c,
          maxLength: max,
          maxLines: lignes,
          decoration: InputDecoration(
              labelText: titre, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) => Page('Ma fiche publique', [
        if (!pret)
          const LinearProgressIndicator()
        else ...[
          Text(enAttente
              ? 'En attente d’approbation.${visible ? ' L’ancienne version reste visible.' : ''}'
              : visible
                  ? 'Ta fiche est visible par le public.'
                  : 'Ta fiche n’est pas encore visible.'),
          const SizedBox(height: 12),
          TextButton.icon(
              icon: const Icon(Icons.photo_camera),
              label: Text(photo.isEmpty ? 'Ajouter ma photo' : 'Changer ma photo'),
              onPressed: choisirPhoto),
          Center(
              child: photo.isNotEmpty
                  ? ClipOval(
                      child: Image.memory(base64Decode(photo),
                          width: 120, height: 120, fit: BoxFit.cover))
                  : CircleAvatar(
                      radius: 60, child: Icon(iconeDe(choix), size: 60))),
          if (photo.isNotEmpty)
            TextButton(
                onPressed: () => setState(() => photo = ''),
                child: const Text('Enlever la photo (afficher une icône)')),
          const Text(
              'Seul le prénom est obligatoire. Sans photo, l’icône de la première spécialité cochée est affichée.',
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          champ(prenom, 'Prénom (obligatoire)', 40),
          champ(region, 'Région desservie', 80),
          champ(presentation, 'Présentation (aucun téléphone ni courriel)', 800, 4),
          const Text('Mes spécialités'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in specialites)
              FilterChip(
                  avatar: Icon(iconesSpecialite[x]),
                  showCheckmark: true,
                  label: Text(x),
                  selected: choix.contains(x),
                  onSelected: (oui) => setState(
                      () => oui ? choix.add(x) : choix.remove(x))),
          ]),
          const SizedBox(height: 16),
          champ(details['competences']!,
              'Mes compétences (ex. : Windows, routeurs, récupération de fichiers)', 500, 3),
          champ(details['forces']!,
              'Mes points forts (ex. : patient, j’explique clairement)', 500, 3),
          champ(details['experience']!, 'Expérience (ex. : 8 ans)', 100),
          champ(details['formation']!, 'Formations et certifications', 500, 3),
          if (message.isNotEmpty) Text(message),
          FilledButton(
              onPressed: enCours ? null : envoyer,
              child: const Text('Envoyer pour approbation')),
          if (visible)
            TextButton(
                onPressed: () => aller(context, FicheTechnicien(uid)),
                child: const Text('Voir ma fiche publique')),
          if (visible || enAttente)
            TextButton(
                onPressed: enCours ? null : retirer,
                child: const Text('Retirer ma fiche')),
        ],
      ]);
}

class FichesAdmin extends StatefulWidget {
  const FichesAdmin({super.key});
  @override
  State<FichesAdmin> createState() => _FichesAdminState();
}

class _FichesAdminState extends State<FichesAdmin> {
  late final attente = base('fichesEnAttente').onValue;
  late final publiques = base('fichesTechs').onValue;

  Future<void> faire(Future<void> Function() action) async {
    final messages = ScaffoldMessenger.of(context);
    try {
      await action();
    } catch (_) {
      messages.showSnackBar(
          const SnackBar(content: Text('Action impossible. Réessaie.')));
    }
  }

  @override
  Widget build(BuildContext context) => Page('Fiches des techniciens', [
        const Text('À approuver',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        StreamBuilder(
          stream: attente,
          builder: (context, snap) {
            if (snap.hasError) return const Text('Accès refusé.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final liste = snap.data!.snapshot.children.toList();
            if (liste.isEmpty) return const Text('Aucune fiche en attente.');
            return Column(children: [
              for (final d in liste)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      apercuFiche(d),
                      Wrap(spacing: 8, children: [
                        FilledButton(
                            onPressed: () => faire(() => FirebaseDatabase
                                    .instance
                                    .ref()
                                    .update({
                                  'fichesTechs/${d.key}': d.value,
                                  'fichesEnAttente/${d.key}': null,
                                })),
                            child: const Text('Approuver')),
                        TextButton(
                            onPressed: () => faire(() => d.ref.remove()),
                            child: const Text('Refuser')),
                      ]),
                    ]),
                  ),
                ),
            ]);
          },
        ),
        const SizedBox(height: 16),
        const Text('Visibles par le public',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        StreamBuilder(
          stream: publiques,
          builder: (context, snap) {
            final liste = snap.data?.snapshot.children.toList() ?? [];
            if (liste.isEmpty) return const Text('Aucune fiche visible.');
            return Column(children: [
              for (final d in liste)
                Card(
                  child: ListTile(
                    leading: photoTech(d, 48),
                    title: Text(valeur(d, 'prenom')),
                    subtitle: Text(valeur(d, 'region')),
                    onTap: () => aller(context, FicheTechnicien(d.key!)),
                    trailing: TextButton(
                        onPressed: () => faire(() => d.ref.remove()),
                        child: const Text('Retirer')),
                  ),
                ),
            ]);
          },
        ),
      ]);
}

// ---------- Présentation « site web » sur ordinateur ----------
bool ordinateur(BuildContext context) =>
    defaultTargetPlatform != TargetPlatform.android &&
    defaultTargetPlatform != TargetPlatform.iOS &&
    MediaQuery.sizeOf(context).width >= 900;

// Depuis le menu : on repart de l’accueil, puis on ouvre la page.
void allerMenu(BuildContext context, Widget page) {
  final nav = Navigator.of(context);
  nav.popUntil((r) => r.isFirst);
  nav.push(routePour(adresseDe(page), page));
}

class EnTeteWeb extends StatelessWidget implements PreferredSizeWidget {
  const EnTeteWeb({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(116);

  Widget lien(BuildContext context, String titre, Widget page) => TextButton(
      onPressed: () => allerMenu(context, page), child: Text(titre));

  @override
  Widget build(BuildContext context) {
    void accueil() => Navigator.of(context).popUntil((r) => r.isFirst);
    return Material(
      color: Theme.of(context).cardTheme.color,
      elevation: 2,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1140),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Column(children: [
                SizedBox(
                  height: 48,
                  child: Row(children: [
                    InkWell(
                      onTap: accueil,
                      child: Row(children: [
                        Image.memory(base64Decode(logoPng),
                            width: 40,
                            height: 40,
                            filterQuality: FilterQuality.medium),
                        const SizedBox(width: 10),
                        Text.rich(TextSpan(
                            style: const TextStyle(
                                fontSize: 24, fontWeight: FontWeight.w800),
                            children: [
                              const TextSpan(text: 'Répare'),
                              TextSpan(
                                  text: 'Toi',
                                  style: TextStyle(
                                      color: styleActuel().accent)),
                            ])),
                        if (MediaQuery.sizeOf(context).width >= 1100) ...[
                          const SizedBox(width: 8),
                          const Text('Version $version',
                              style: TextStyle(fontSize: 11)),
                        ],
                      ]),
                    ),
                    const Spacer(),
                    const AccesEquipe(),
                    const PastilleCredits(),
                    const BoutonStyle(compact: true),
                    const SizedBox(width: 8),
                    const BoutonsCompte(entete: true),
                  ]),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 44,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        TextButton(
                            onPressed: accueil, child: const Text('Accueil')),
                        lien(context, 'J’ai un problème',
                            const Groupe('J’ai un problème')),
                        lien(context, 'Outils', const Groupe('Outils')),
                        lien(context, 'Apprendre', const Groupe('Apprendre')),
                        lien(context, 'Protéger vos données', const Donnees()),
                        lien(context, 'Demander une solution',
                            const DemanderSolution()),
                        SiTech(
                            child: lien(context, 'Nos techniciens',
                                const NosTechniciens())),
                        lien(context, 'Comment ça marche ?',
                            const CommentCaMarche()),
                        lien(context, 'Nous joindre', const Joindre()),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class PiedWeb extends StatelessWidget {
  const PiedWeb({super.key});

  Widget colonne(
          BuildContext context, String titre, List<(String, Widget)> liens) =>
      SizedBox(
        width: 240,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titre, style: const TextStyle(fontWeight: FontWeight.bold)),
          for (final (nom, page) in liens)
            if (nom == 'Nos techniciens')
              SiTech(
                  child: TextButton(
                      onPressed: () => allerMenu(context, page),
                      child: Text(nom)))
            else
              TextButton(
                  onPressed: () => allerMenu(context, page), child: Text(nom)),
        ]),
      );

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).cardTheme.color,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
          child: Column(children: [
            Wrap(
                spacing: 40,
                runSpacing: 24,
                alignment: WrapAlignment.center,
                children: [
                  colonne(context, 'Explorer', const [
                    ('J’ai un problème', Groupe('J’ai un problème')),
                    ('Outils', Groupe('Outils')),
                    ('Apprendre', Groupe('Apprendre')),
                    ('Nos techniciens', NosTechniciens()),
                  ]),
                  colonne(context, 'RépareToi', const [
                    ('Comment ça marche ?', CommentCaMarche()),
                    ('Qui sommes-nous ?', QuiSommesNous()),
                    ('Nous joindre', Joindre()),
                    ('Devenir commanditaire', ProposerCommandite()),
                  ]),
                  colonne(context, 'Informations', const [
                    ('Confidentialité', Confidentialite()),
                    ('Donner mon avis', DonnerAvis()),
                    ('Proposer du contenu', ProposerContenu()),
                  ]),
                ]),
            const SizedBox(height: 24),
            const Text(
                'RépareToi · Une production RSL Informatique · © 2026 Tous droits réservés · Version $version',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12)),
          ]),
        ),
      );
}

class AccueilWeb extends StatelessWidget {
  const AccueilWeb({super.key});

  @override
  Widget build(BuildContext context) => Page('RépareToi', [
        const Bonjour(),
        const BandeauAnnonce(),
        const AlerteDemandes(),
        const MesMessages(),
        const AlerteSuivi(),
        const AlerteFactures(),
        const AlerteSatisfaction(),
        const AlerteRetours(),
        const AlerteAvis(),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            flex: 3,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Un problème informatique ? Répare-le toi-même.',
                      style: TextStyle(
                          fontSize: 40,
                          height: 1.15,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  const SiTech(
                      sinon: Text('Des solutions simples, étape par étape.',
                          style: TextStyle(fontSize: 18)),
                      child: Text(
                          'Des solutions simples, étape par étape. Et un technicien quand ça se complique.',
                          style: TextStyle(fontSize: 18))),
                  const SizedBox(height: 20),
                  const Recherche(),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                      icon: const Icon(Icons.build),
                      label: const Text('J’ai un problème'),
                      onPressed: () => aller(
                          context, const Groupe('J’ai un problème'))),
                ]),
          ),
          const SizedBox(width: 40),
          const SiTech(child: Expanded(flex: 2, child: BandeauTech())),
        ]),
        const SizedBox(height: 32),
        const TuilesAccueil(),
        const SizedBox(height: 16),
        const CompteurPublic(),
        const SizedBox(height: 24),
        SelonMembre((membre) =>
            membre ? const EtatReseaux() : const SizedBox.shrink()),
        const InfosDuJour(),
        const CompteurRegles(),
        const Temoignages(),
        const AppuyerRepareToi(),
        const Commanditaires(),
      ]);
}

// ---------- Comment ça marche : un exemple avec des flèches ----------
class CommentCaMarche extends StatelessWidget {
  const CommentCaMarche({super.key});

  // Grosse flèche rouge qui montre où appuyer.
  Widget fleche(String texte) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          Text(texte,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.redAccent, fontWeight: FontWeight.w900)),
          const Icon(Icons.arrow_downward, color: Colors.redAccent, size: 40),
        ]),
      );

  Widget miniTuile(int rang, IconData icone, String titre, bool choisie) {
    final (fond, encre) = styleActuel().tuiles[rang];
    return Expanded(
      child: Column(children: [
        SizedBox(height: 62, child: choisie ? fleche('Ici') : null),
        Container(
          height: 80,
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
              color: fond,
              borderRadius: BorderRadius.circular(16),
              border: choisie
                  ? Border.all(color: Colors.redAccent, width: 3)
                  : null),
          child:
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icone, color: encre, size: 28),
            Text(titre,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                    color: encre, fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
    );
  }

  Widget ligne(IconData icone, String titre, {bool choisie = false}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            border: Border.all(
                color: choisie ? Colors.redAccent : Colors.grey,
                width: choisie ? 3 : 1),
            borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icone, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(titre)),
          const Icon(Icons.expand_more),
        ]),
      );

  Widget etape(int n, String titre, String explication, List<Widget> image) =>
      Card(
        margin: const EdgeInsets.only(bottom: 4),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              CircleAvatar(radius: 16, child: Text('$n')),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(titre,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold))),
            ]),
            const SizedBox(height: 6),
            Text(explication),
            const SizedBox(height: 8),
            ...image,
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const suite = Icon(Icons.keyboard_double_arrow_down, size: 36);
    return Page('Comment ça marche ?', [
      const Text('Exemple : « Mon imprimante n’imprime plus. »',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      etape(1, 'À l’accueil', 'Choisis « J’ai un problème ».', [
        Row(children: [
          miniTuile(0, Icons.build, 'J’ai un problème', true),
          miniTuile(1, Icons.handyman, 'Outils', false),
          miniTuile(2, Icons.lightbulb, 'Apprendre', false),
        ]),
      ]),
      suite,
      etape(2, 'Choisis ce qui ne va pas', 'Ici, c’est l’imprimante.', [
        Row(children: [
          miniTuile(0, Icons.wifi, 'Internet', false),
          miniTuile(1, Icons.print, 'Imprimante', true),
          miniTuile(2, Icons.speed, 'Ordinateur lent', false),
        ]),
      ]),
      suite,
      etape(3, 'Ouvre une solution',
          'Touche un titre pour voir quoi faire, puis essaie.', [
        fleche('Touche le titre'),
        ligne(Icons.build_circle, 'Vérifier l’imprimante', choisie: true),
        ligne(Icons.build_circle, 'Vider la file d’attente'),
      ]),
      suite,
      SiTech(
          sinon: etape(4, 'Toujours pas réglé ?', 'Pose ta question, c’est gratuit.', [
            fleche('Demande une solution'),
            const Card(
              child: ListTile(
                leading: Icon(Icons.help_center),
                title: Text('Demander une solution'),
              ),
            ),
          ]),
          child: etape(4, 'Toujours pas réglé ?', 'Un technicien peut t’aider.', [
        fleche('Demande de l’aide'),
        const Card(
          child: ListTile(
            leading: Icon(Icons.support_agent),
            title: Text('Demander de l’aide'),
            subtitle: Text('Il faut un compte gratuit.'),
          ),
        ),
      ])),
      const SizedBox(height: 16),
      FilledButton.icon(
        icon: const Icon(Icons.play_arrow),
        label: const Text('Essayer maintenant'),
        onPressed: () => aller(context, const Groupe('J’ai un problème')),
      ),
    ]);
  }
}

// ---------- Bloquer les pubs : installer uBlock Origin (version officielle) ----------
class BloquerPubs extends StatelessWidget {
  const BloquerPubs({super.key});
  static const firefox =
      'https://addons.mozilla.org/firefox/addon/ublock-origin/';
  static const chrome =
      'https://chromewebstore.google.com/detail/ublock-origin-lite/ddkjiahejlhfcafbddmgiahcphecmpfh';

  Widget etape(int n, String texte, IconData icone, String bouton) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            CircleAvatar(radius: 14, child: Text('$n')),
            const SizedBox(width: 10),
            Expanded(child: Text(texte)),
          ]),
          const Icon(Icons.arrow_downward, color: Colors.redAccent, size: 34),
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
                border: Border.all(color: Colors.redAccent, width: 3),
                borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icone),
              const SizedBox(width: 8),
              Flexible(
                  child: Text(bouton,
                      style: const TextStyle(fontWeight: FontWeight.bold))),
            ]),
          ),
        ],
      );

  Widget carte(BuildContext context, String titre, String nom, String lien,
          String ajouter) =>
      Card(
        child: ExpansionTile(
          title: Text(titre),
          subtitle: Text(nom),
          childrenPadding: const EdgeInsets.all(16),
          children: [
            etape(1, 'Ouvre la page officielle.', Icons.open_in_new,
                'Bouton « Ouvrir la page officielle » ci-dessous'),
            etape(2, 'Sur cette page, appuie sur le bouton d’ajout.',
                Icons.add_circle, ajouter),
            etape(3, 'Ton navigateur demande si tu es d’accord.',
                Icons.check_circle, 'Ajouter'),
            FilledButton.icon(
              icon: const Icon(Icons.open_in_new),
              label: const Text('Ouvrir la page officielle'),
              onPressed: () => ouvrirLien(context, lien),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Page('Bloquer les pubs', [
        const Text(
            'uBlock Origin est un bloqueur de publicités gratuit. Choisis ton navigateur, sur ton ordinateur.'),
        const SizedBox(height: 12),
        carte(context, 'J’utilise Firefox', 'uBlock Origin', firefox,
            'Ajouter à Firefox'),
        carte(context, 'J’utilise Chrome', 'uBlock Origin Lite (version allégée)',
            chrome, 'Ajouter à Chrome'),
        const SizedBox(height: 12),
        const Text(
            'Attention : installe seulement avec les boutons ci-dessus et vérifie que l’auteur est Raymond Hill. Un faux bloqueur peut t’espionner ou ajouter des publicités.'),
        const SizedBox(height: 8),
        const Text(
            'Un site ne s’affiche plus bien ? Clique sur l’icône du bloqueur et désactive-le pour ce site.'),
      ]);
}
