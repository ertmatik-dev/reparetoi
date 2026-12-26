import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';

void main() => runApp(const App());

const services = {
  'Internet / Wi-Fi': Icons.wifi,
  'Imprimante': Icons.print,
  'Ordinateur lent': Icons.speed,
  'Virus / piratage': Icons.bug_report,
  'Installation': Icons.settings_input_component,
  'Formation': Icons.school,
};

class Tech {
  final String nom;
  final double km, note;
  final int tarif; // $ de l'heure, exemple fictif
  const Tech(this.nom, this.km, this.note, this.tarif);
}

const techs = [
  Tech('Alex (fictif)', 2.4, 4.9, 85),
  Tech('Sam (fictif)', 5.1, 4.7, 75),
  Tech('Dominique (fictif)', 8.0, 4.8, 80),
];

class Demande {
  final String service, description;
  final bool surPlace;
  const Demande(this.service, this.description, this.surPlace);
}

void aller(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'RépareToi.ca',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorSchemeSeed: const Color(0xFF00E5FF),
          scaffoldBackgroundColor: const Color(0xFF070B1F),
          appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFF070B1F), centerTitle: true),
        ),
        home: const Accueil(),
      );
}

class Page extends StatelessWidget {
  final String titre;
  final List<Widget> enfants;
  const Page(this.titre, this.enfants, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(titre)),
        body: SafeArea(
            child: ListView(
                padding: const EdgeInsets.all(16), children: enfants)),
      );
}

class Accueil extends StatelessWidget {
  const Accueil({super.key});
  @override
  Widget build(BuildContext context) => Page('RépareToi.ca', [
        const Text('De quoi as-tu besoin ?',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 20)),
        const SizedBox(height: 16),
        GridView.extent(
          maxCrossAxisExtent: 220,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          children: [
            for (final s in services.entries) Tuile(s.key, s.value),
            const Tuile('Trucs et astuces', Icons.lightbulb),
            const Tuile('Mes demandes', Icons.history),
            const Tuile('Top 10 Windows', Icons.window),
          ],
        ),
      ]);
}

class Tuile extends StatelessWidget {
  final String nom;
  final IconData icone;
  const Tuile(this.nom, this.icone, {super.key});

  @override
  Widget build(BuildContext context) {
    const cyan = Color(0xFF00E5FF);
    const violet = Color(0xFF8B5CF6);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [cyan, violet]),
        boxShadow: const [BoxShadow(color: Color(0x6600E5FF), blurRadius: 16)],
      ),
      padding: const EdgeInsets.all(2),
      child: Material(
        color: const Color(0xFF111936),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => aller(context,
              nom == 'Mes demandes'
                  ? const MesDemandes()
                  : nom == 'Trucs et astuces'
                  ? const Astuces()
                  : nom == 'Top 10 Windows'
                      ? const TopWindows()
                      : Solutions(nom)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icone, size: 56, color: cyan),
              const SizedBox(height: 12),
              Text(nom,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ],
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
    Solution('Premier scan avec AdwCleaner (Windows)',
        'Gratuit, de Malwarebytes. Télécharge-le seulement du site officiel, lance l’analyse et vérifie les résultats avant de nettoyer. Il vise les publiciels et programmes indésirables, pas tous les virus.',
        'https://www.malwarebytes.com/adwcleaner/'),
    Solution('Analyse complète avec Sécurité Windows',
        'Ouvre Sécurité Windows, Protection contre les virus, Options d’analyse, puis lance une analyse complète.'),
    Solution('Argent ou mots de passe à risque ?',
        'Déconnecte l’appareil d’Internet. Depuis un autre appareil, change tes mots de passe et avise ta banque. Demande un technicien.'),
  ],
  'Installation': [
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
  Widget build(BuildContext context) => Page('Trucs et astuces', [
        for (final a in astuces)
          Card(
            child: ExpansionTile(
              title: Text(a.titre),
              expandedAlignment: Alignment.centerLeft,
              childrenPadding: const EdgeInsets.all(16),
              children: [Text(a.texte)],
            ),
          ),
      ]);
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
  Widget build(BuildContext context) => Page(service, [
        const Text(
            'Essaie ceci d’abord. Odeur de brûlé ou batterie gonflée : arrête, et débranche seulement si c’est sans danger. Fumée ou feu : sors et compose le 911.'),
        const SizedBox(height: 12),
        DejaRegle(service),
        if (service == 'Imprimante')
          Card(
            child: ListTile(
              leading: const Icon(Icons.format_color_fill),
              title: const Text('Trouver ma cartouche'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => aller(context, const Cartouche()),
            ),
          ),
        for (final x in solutions[service] ?? const <Solution>[])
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
            if (context.mounted) {
              Navigator.popUntil(context, (r) => r.isFirst);
            }
          },
          child: const Text('C’est réglé'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => aller(context, Formulaire(service)),
          child: const Text('Trouver un technicien'),
        ),
      ]);
}

class Formulaire extends StatefulWidget {
  final String service;
  const Formulaire(this.service, {super.key});
  @override
  State<Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends State<Formulaire> {
  final texte = TextEditingController();
  bool surPlace = false;

  @override
  void dispose() {
    texte.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Page(widget.service, [
        TextField(
          controller: texte,
          maxLines: 4,
          decoration: const InputDecoration(
              labelText: 'Décris ton problème', border: OutlineInputBorder()),
        ),
        SwitchListTile(
          title: const Text('Technicien sur place'),
          subtitle: Text(surPlace ? 'Visite chez toi' : 'Aide à distance'),
          value: surPlace,
          onChanged: (v) => setState(() => surPlace = v),
        ),
        FilledButton(
          onPressed: () => aller(context,
              Choix(Demande(widget.service, texte.text, surPlace))),
          child: const Text('Voir les techniciens'),
        ),
      ]);
}

class Choix extends StatelessWidget {
  final Demande demande;
  const Choix(this.demande, {super.key});
  @override
  Widget build(BuildContext context) => Page('Techniciens proches', [
        for (final t in techs)
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Text(t.nom[0])),
              title: Text(t.nom),
              subtitle:
                  Text('${t.km} km, note ${t.note}, ${t.tarif} \$ / heure'),
              onTap: () => aller(context, Confirmation(demande, t)),
            ),
          ),
      ]);
}

class Confirmation extends StatelessWidget {
  final Demande demande;
  final Tech tech;
  const Confirmation(this.demande, this.tech, {super.key});
  @override
  Widget build(BuildContext context) => Page('Confirmer', [
        Text('Service : ${demande.service}'),
        Text('Type : ${demande.surPlace ? 'sur place' : 'à distance'}'),
        Text('Description : ${demande.description}'),
        Text('Technicien : ${tech.nom}'),
        Text('Estimation pour 1 heure : ${tech.tarif} \$ plus taxes'),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            enregistrer(demande.service, 'Envoyé à un technicien',
                demande.description);
            aller(context, Suivi(demande, tech));
          },
          child: const Text('Envoyer la demande'),
        ),
      ]);
}

class Suivi extends StatefulWidget {
  final Demande demande;
  final Tech tech;
  const Suivi(this.demande, this.tech, {super.key});
  @override
  State<Suivi> createState() => _SuiviState();
}

class _SuiviState extends State<Suivi> {
  int etape = 0;

  @override
  Widget build(BuildContext context) {
    final etapes = [
      'Demande envoyée',
      'Acceptée par ${widget.tech.nom}',
      widget.demande.surPlace ? 'Technicien en route' : 'Connexion à distance',
      'Terminé',
    ];
    return Page('Suivi', [
      for (var i = 0; i < etapes.length; i++)
        ListTile(
          leading: Icon(
              i <= etape ? Icons.check_circle : Icons.radio_button_unchecked),
          title: Text(etapes[i]),
        ),
      FilledButton(
        onPressed: () {
          if (etape < etapes.length - 1) {
            setState(() => etape++);
          } else {
            Navigator.popUntil(context, (r) => r.isFirst);
          }
        },
        child: Text(etape < etapes.length - 1
            ? 'Simuler l’étape suivante'
            : 'Retour à l’accueil'),
      ),
    ]);
  }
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
              subtitle: SelectableText(l.value),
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
      'Le support normal est terminé depuis le 14 octobre 2025. Passe à Windows 11 si ton PC est compatible. Sinon, inscris-le aux mises à jour de sécurité prolongées (ESU), offertes jusqu’au 12 octobre 2027 aux appareils admissibles.'),
];

class TopWindows extends StatelessWidget {
  const TopWindows({super.key});
  @override
  Widget build(BuildContext context) => Page('Top 10 Windows', [
        for (final q in topWindows)
          Card(
            child: ExpansionTile(
              title: Text(q.titre),
              childrenPadding: const EdgeInsets.all(16),
              children: [Text(q.texte)],
            ),
          ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () =>
              aller(context, const Formulaire('Problème Windows')),
          child: const Text('Trouver un technicien'),
        ),
      ]);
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
