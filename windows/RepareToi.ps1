# -Tray : démarre sans fenêtre, près de l'horloge (démarrage avec Windows).
param([switch]$Tray)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

# Un seul RépareToi à la fois : un deuxième lancement réveille le premier.
$script:reveil = $null
try {
    $premier = $false
    $script:reveil = New-Object Threading.EventWaitHandle($false, [Threading.EventResetMode]::AutoReset, 'Local\RSL.RepareToi.Ouvrir', [ref]$premier)
    if (-not $premier) { if (-not $Tray) { [void]$script:reveil.Set() }; exit }
} catch { }

# Identité propre dans la barre des tâches (sinon Windows l'associe à PowerShell).
try {
    Add-Type -Namespace RT -Name Barre -MemberDefinition '[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);'
    [void][RT.Barre]::SetCurrentProcessExplicitAppUserModelID('RSL.RepareToi')
} catch { }

# Numéro de version : à augmenter à chaque mise à jour (002, 003...).
$build = 28
$version = 'Beta-Build-{0:D3}' -f $build
$site = 'https://reparetoi.netlify.app/'
$dossier = $PSScriptRoot
$urlMaj = 'https://raw.githubusercontent.com/ertmatik-dev/reparetoi/main/windows'

# ---------- Journal des erreurs ----------
$fichierJournal = Join-Path (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'RepareToi') 'erreurs.log'
function NoterErreur($ou, $erreur) {
    try {
        [void](New-Item -ItemType Directory -Path (Split-Path $fichierJournal) -Force)
        if ((Test-Path -LiteralPath $fichierJournal) -and (Get-Item -LiteralPath $fichierJournal).Length -gt 200KB) {
            $fin = @(Get-Content -LiteralPath $fichierJournal -Encoding UTF8 -Tail 300)
            Set-Content -LiteralPath $fichierJournal -Value $fin -Encoding UTF8
        }
        $lignes = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $version | $ou", "  $($erreur.Exception.Message)", "  Ligne $($erreur.InvocationInfo.ScriptLineNumber) : $("$($erreur.InvocationInfo.Line)".Trim())"
        Add-Content -LiteralPath $fichierJournal -Value $lignes -Encoding UTF8
    } catch { }
}
trap { NoterErreur 'Programme' $_; continue }

function Couleur($h) { [Drawing.ColorTranslator]::FromHtml($h) }
function Police($taille, $style = 'Regular') { New-Object Drawing.Font('Segoe UI', $taille, [Drawing.FontStyle]$style) }
function Go($o) { [math]::Round($o / 1GB) }

function Ouvrir($cible) {
    try { Start-Process $cible } catch { Message "Impossible d'ouvrir : $cible" }
}
function Message($t) { [void][Windows.Forms.MessageBox]::Show($t, 'RépareToi') }
function Confirmer($t) { [Windows.Forms.MessageBox]::Show($t, 'RépareToi', 'YesNo', 'Question') -eq 'Yes' }

# Prépare la commande : tout ce qu'elle écrit va dans un journal, puis un fichier signale la fin.
function Preparer($commande, $journal, $encodage) {
    $j = $journal.Replace("'", "''")
    $enc = if ($encodage) { "try { [Console]::OutputEncoding = [Text.Encoding]::$encodage } catch {}; " } else { '' }
    "$enc`$ProgressPreference='SilentlyContinue'; try { & { $commande } *>&1 | Out-File -LiteralPath '$j' -Encoding utf8 -Width 200 } finally { Set-Content -LiteralPath '$j.fin' 'fin' }"
}

# Lance une commande sans fenêtre PowerShell et montre l'avancement dans RépareToi.
function Executer($titre, $commande, [switch]$Admin, $encodage) {
    $script:journal = Join-Path $env:TEMP "RepareToi-$([guid]::NewGuid().ToString('N')).txt"
    $code = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes((Preparer $commande $script:journal $encodage)))
    $arguments = "-NoProfile -NonInteractive -EncodedCommand $code"
    try {
        if ($Admin) {
            Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList $arguments -ErrorAction Stop
        } else {
            $info = New-Object Diagnostics.ProcessStartInfo('powershell.exe', $arguments)
            $info.UseShellExecute = $false
            $info.CreateNoWindow = $true
            [void][Diagnostics.Process]::Start($info)
        }
    } catch { Message 'Action annulée.'; return }

    $d = New-Object Windows.Forms.Form
    $d.Text = 'RépareToi'
    $d.ClientSize = New-Object Drawing.Size(660, 460)
    $d.StartPosition = 'CenterParent'
    $d.BackColor = Couleur '#F4F6FA'
    $d.ForeColor = Couleur '#1F2937'

    $script:sortie = New-Object Windows.Forms.TextBox
    $script:sortie.Multiline = $true
    $script:sortie.ReadOnly = $true
    $script:sortie.ScrollBars = 'Both'
    $script:sortie.WordWrap = $false
    $script:sortie.Font = New-Object Drawing.Font('Consolas', 10)
    $script:sortie.BackColor = Couleur '#FFFFFF'
    $script:sortie.ForeColor = Couleur '#1F2937'
    $script:sortie.Dock = 'Fill'

    $script:barre = New-Object Windows.Forms.ProgressBar
    $script:barre.Style = 'Marquee'
    $script:barre.Dock = 'Top'
    $script:barre.Height = 14

    $script:etatTache = New-Object Windows.Forms.Label
    $script:etatTache.Text = "$titre`nEn cours, merci de patienter..."
    $script:etatTache.Font = Police 12 'Bold'
    $script:etatTache.ForeColor = Couleur '#1D4ED8'
    $script:etatTache.Dock = 'Top'
    $script:etatTache.Height = 62
    $script:etatTache.Padding = New-Object Windows.Forms.Padding(8)
    $script:titreTache = $titre
    $script:fini = $false

    $d.Controls.Add($script:sortie)
    $d.Controls.Add($script:barre)
    $d.Controls.Add($script:etatTache)

    $minuterie = New-Object Windows.Forms.Timer
    $minuterie.Interval = 1000
    $minuterie.Add_Tick({
        $termine = Test-Path -LiteralPath "$($script:journal).fin"
        try {
            $flux = New-Object IO.FileStream($script:journal, 'Open', 'Read', 'ReadWrite')
            $lecteur = New-Object IO.StreamReader($flux, [Text.Encoding]::UTF8)
            $texte = $lecteur.ReadToEnd().Replace("`0", '')
            $lecteur.Close()
            $texte = ($texte -split "`r?`n") -join "`r`n"
            if ($texte -ne $script:sortie.Text) {
                $script:sortie.Text = $texte
                $script:sortie.SelectionStart = $texte.Length
                $script:sortie.ScrollToCaret()
            }
        } catch { }
        if ($termine) {
            $script:fini = $true
            $this.Stop()
            $script:barre.Visible = $false
            $script:etatTache.Text = "$($script:titreTache)`nTerminé. Tu peux fermer cette fenêtre."
        }
    })
    $d.Add_FormClosing({
        param($emetteur, $e)
        if (-not $script:fini -and -not (Confirmer 'La tâche n''est pas terminée. Elle continuera sans être affichée. Fermer quand même ?')) { $e.Cancel = $true }
    })
    $minuterie.Start()
    [void]$d.ShowDialog($f)
    $minuterie.Dispose()
    $d.Dispose()
    if ($script:fini) { Remove-Item -LiteralPath $script:journal, "$($script:journal).fin" -Force -ErrorAction SilentlyContinue }
}

# ---------- Nouveautés ----------
# Une ligne par version, la plus récente en haut. À compléter à chaque mise à jour.
$nouveautes = @(
    @(28, 'Solutions : recherche par mot et bouton « Ça n''a pas réglé mon problème ».'),
    @(27, 'Statistique d''utilisation anonyme, envoyée seulement si tu acceptes.'),
    @(26, 'Correction : la mise à jour n''est plus bloquée par le fichier du logo.'),
    @(25, 'Les boutons arrière et avant de la souris fonctionnent (aussi Alt + flèche gauche ou droite).'),
    @(24, 'Solutions : bouton Retour en haut et en bas, et chaque page s''ouvre au début.'),
    @(23, 'Nouvelle apparence, rapport de santé à imprimer ou en PDF, et journal des erreurs.'),
    @(22, 'Nouveau menu Solutions : fiches du site, solutions publiées et alerte pour les nouvelles.'),
    @(21, 'RépareToi peut rester près de l''horloge et t''avertir des mises à jour et des nouvelles.'),
    @(20, 'Mon compte : option « Rester connecté » après la fermeture du logiciel.'),
    @(19, 'Correction : fermeture et réouverture après une mise à jour.'),
    @(18, 'Bilan de santé : analyse des logiciels, de la mémoire et du processeur.'),
    @(17, 'Pilotes : installation directe des outils officiels de Dell, Lenovo et Intel.'),
    @(16, 'Redémarrage automatique après une mise à jour. Le numéro de version ouvre la liste des changements.'),
    @(15, 'État de la mise à jour visible à l''ouverture.'),
    @(14, 'Bilan de santé : version de Windows et compatibilité avec Windows 11.'),
    @(13, 'Mises à jour : indicateur batterie ou secteur.'),
    @(12, 'C''est quoi mon ordi ? : section « Mon compte » retirée quand on est déjà connecté.'),
    @(11, 'Lien « Mise à jour disponible » et vérification toutes les 30 minutes.'),
    @(10, 'Version d''essai de la mise à jour automatique.'),
    @(9, 'L''installateur ferme et remplace l''ancienne version.'),
    @(8, 'Correction : la fenêtre ne s''ouvrait pas après l''installation.'),
    @(7, 'Installateur avec raccourcis et logo.'),
    @(6, 'Mise à jour automatique par GitHub.'),
    @(5, 'Mon profil : renseignements enregistrés.'),
    @(4, 'Installation groupée de logiciels.'),
    @(3, 'Création de compte et vérification du courriel.'),
    @(2, 'Recherche et installation de pilotes par Windows Update.'),
    @(1, 'Première version numérotée.')
)

function AfficherNouveautes {
    $d = New-Object Windows.Forms.Form
    $d.Text = 'RépareToi - Quoi de neuf ?'
    $d.ClientSize = New-Object Drawing.Size(560, 440)
    $d.StartPosition = 'CenterParent'
    $d.BackColor = Couleur '#F4F6FA'
    $t = New-Object Windows.Forms.TextBox
    $t.Multiline = $true
    $t.ReadOnly = $true
    $t.ScrollBars = 'Vertical'
    $t.Dock = 'Fill'
    $t.Font = Police 11
    $t.BackColor = Couleur '#FFFFFF'
    $t.ForeColor = Couleur '#1F2937'
    $t.Text = ($nouveautes | ForEach-Object { "Beta-Build-{0:D3}`r`n{1}" -f $_[0], $_[1] }) -join "`r`n`r`n"
    $t.SelectionStart = 0
    $t.SelectionLength = 0
    $d.Controls.Add($t)
    [void]$d.ShowDialog($f)
    $d.Dispose()
}

# ---------- Mise à jour ----------
# Seuls ces fichiers peuvent être remplacés.
$fichiersMaj = 'RepareToi.ps1', 'MonOrdi.ps1', 'logo.png'

# Télécharge tout à part, vérifie chaque fichier, puis seulement remplace.
function InstallerMaj($maj) {
    $temp = Join-Path ([IO.Path]::GetTempPath()) "RepareToi-maj-$([guid]::NewGuid().ToString('N'))"
    [void](New-Item -ItemType Directory -Path $temp)
    try {
        foreach ($nom in $fichiersMaj) {
            $attendu = "$($maj.fichiers.$nom)"
            if (-not $attendu) { throw "Liste incomplète : $nom" }
            $cible = Join-Path $temp $nom
            Invoke-WebRequest -Uri "$urlMaj/$($nom)?b=$($maj.build)" -OutFile $cible -UseBasicParsing -TimeoutSec 60
            if ((Get-FileHash -LiteralPath $cible -Algorithm SHA256).Hash -ne $attendu) { throw "Fichier incomplet ou différent : $nom" }
        }
        # Seuls les fichiers différents sont remplacés. Au moindre échec, tout est remis comme avant.
        $remplaces = @()
        try {
            foreach ($nom in $fichiersMaj) {
                $place = Join-Path $dossier $nom
                if (Test-Path -LiteralPath $place) {
                    if ((Get-FileHash -LiteralPath $place -Algorithm SHA256).Hash -eq "$($maj.fichiers.$nom)") { continue }
                    Copy-Item -LiteralPath $place -Destination "$place.ancien" -Force -ErrorAction Stop
                }
                Copy-Item -LiteralPath (Join-Path $temp $nom) -Destination $place -Force -ErrorAction Stop
                $remplaces += $place
            }
        } catch {
            foreach ($place in $remplaces) { Copy-Item -LiteralPath "$place.ancien" -Destination $place -Force -ErrorAction SilentlyContinue }
            throw
        }
    } finally { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
}

# Change le lien du menu selon qu'une version plus récente existe ou non.
function AfficherMaj($nouveau) {
    if ($nouveau -gt $build) {
        $verifier.Text = 'Mise à jour disponible'
        $verifier.LinkColor = Couleur '#FBBF24'
        $verifier.Font = Police 10 'Bold'
    } else {
        $verifier.Text = 'Logiciel à jour ✔'
        $verifier.LinkColor = Couleur '#4ADE80'
        $verifier.Font = Police 9
    }
}

# -Discret : regarde seulement et change le lien, sans ouvrir de message.
function ChercherMaj([switch]$Silencieux, [switch]$Discret) {
    try {
        $ProgressPreference = 'SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $maj = Invoke-RestMethod -Uri "$urlMaj/maj.json?t=$([DateTime]::Now.Ticks)" -TimeoutSec 6
        $nouveau = [int]$maj.build
    } catch {
        $verifier.Text = 'Mise à jour non vérifiée'
        $verifier.LinkColor = Couleur '#94A3B8'
        $verifier.Font = Police 9
        if (-not $Silencieux -and -not $Discret) { Message 'Impossible de vérifier les mises à jour. Vérifie ta connexion Internet.' }
        return
    }
    $script:versionOfferte = $nouveau
    AfficherMaj $nouveau
    if ($Discret) { return }
    if ($nouveau -le $build) {
        if (-not $Silencieux) { Message "Tu as déjà la dernière version ($version)." }
        return
    }
    if (-not (Confirmer ("Une nouvelle version est offerte : Beta-Build-{0:D3}.`nTu as $version.`n`nL'installer maintenant ? RépareToi se fermera et se rouvrira tout seul." -f $nouveau))) { return }
    try { InstallerMaj $maj }
    catch { Message "La mise à jour n'a pas été faite. Ton programme n'a pas changé.`n$($_.Exception.Message)"; return }
    Redemarrer
}

# Ouvre la nouvelle version, puis ferme complètement celle-ci.
function Redemarrer {
    if ($script:reveil) { $script:reveil.Dispose(); $script:reveil = $null }
    $exe = Join-Path $dossier 'RepareToi.exe'
    try {
        if (Test-Path -LiteralPath $exe) { Start-Process -FilePath $exe -ErrorAction Stop }
        else { Start-Process wscript.exe -ArgumentList "`"$(Join-Path $dossier 'Ouvrir RepareToi.vbs')`"" -ErrorAction Stop }
    } catch {
        Message "La mise à jour est installée, mais RépareToi n'a pas pu se rouvrir. Il va se fermer : ouvre-le avec le raccourci."
    }
    if ($script:icone) { $script:icone.Visible = $false }
    $f.Hide()
    [Environment]::Exit(0)
}

# ---------- Fenêtre ----------
$f = New-Object Windows.Forms.Form
$f.Text = "RépareToi pour Windows  -  $version"
$f.ClientSize = New-Object Drawing.Size(880, 660)
$f.MinimumSize = New-Object Drawing.Size(896, 620)
$f.StartPosition = 'CenterScreen'
$f.BackColor = Couleur '#F4F6FA'
$f.ForeColor = Couleur '#1F2937'

$zone = New-Object Windows.Forms.FlowLayoutPanel
$zone.Dock = 'Fill'
$zone.FlowDirection = 'TopDown'
$zone.WrapContents = $false
$zone.AutoScroll = $true
$zone.Padding = New-Object Windows.Forms.Padding(28, 22, 20, 20)

$menu = New-Object Windows.Forms.FlowLayoutPanel
$menu.Dock = 'Left'
$menu.Width = 220
$menu.FlowDirection = 'TopDown'
$menu.WrapContents = $false
$menu.BackColor = Couleur '#0F172A'
$menu.ForeColor = [Drawing.Color]::White
$menu.Padding = New-Object Windows.Forms.Padding(10)
$menu.AutoScroll = $true

$f.Controls.Add($zone)
$f.Controls.Add($menu)

# Logo : dans le menu et comme icône de la fenêtre.
$fichierLogo = Join-Path $dossier 'logo.png'
if (Test-Path -LiteralPath $fichierLogo) {
    try {
        # Lu en mémoire, pour que la mise à jour puisse remplacer le fichier.
        $flux = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($fichierLogo))
        $logo = New-Object Drawing.Bitmap($flux)
        $image = New-Object Windows.Forms.PictureBox
        $image.Image = $logo
        $image.SizeMode = 'Zoom'
        $image.Size = New-Object Drawing.Size(196, 72)
        $menu.Controls.Add($image)
        $nomApp = New-Object Windows.Forms.Label
        $nomApp.Text = 'RépareToi'
        $nomApp.Font = Police 15 'Bold'
        $nomApp.TextAlign = 'MiddleCenter'
        $nomApp.Size = New-Object Drawing.Size(196, 36)
        $menu.Controls.Add($nomApp)
        $fichierIcone = Join-Path $dossier 'RepareToi.ico'
        if (Test-Path -LiteralPath $fichierIcone) { $f.Icon = New-Object Drawing.Icon($fichierIcone) }
        else { $f.Icon = [Drawing.Icon]::FromHandle($logo.GetHicon()) }
    } catch { }
}

function Texte($t, $taille = 11, $couleur = '#1F2937', $style = 'Regular') {
    $e = New-Object Windows.Forms.Label
    $e.UseMnemonic = $false
    $e.Text = $t
    $e.Font = Police $taille $style
    $e.ForeColor = Couleur $couleur
    $e.AutoSize = $true
    $e.MaximumSize = New-Object Drawing.Size(590, 0)
    $e.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 10)
    $zone.Controls.Add($e)
}
function Titre($t) { Texte $t 20 '#0F172A' 'Bold' }

function Bouton($t, $action, $parent = $zone, $largeur = 420) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $t
    $b.UseMnemonic = $false
    $b.Size = New-Object Drawing.Size($largeur, 40)
    $b.FlatStyle = 'Flat'
    $b.FlatAppearance.BorderColor = Couleur '#CBD5E1'
    $b.FlatAppearance.MouseOverBackColor = Couleur '#EFF6FF'
    $b.BackColor = [Drawing.Color]::White
    $b.ForeColor = Couleur '#0F172A'
    $b.Font = Police 10
    $b.TextAlign = 'MiddleLeft'
    $b.Padding = New-Object Windows.Forms.Padding(10, 0, 0, 0)
    $b.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 8)
    $b.Cursor = 'Hand'
    $b.Tag = $action
    $b.Add_Click({
        $nom = $this.Text
        try { & $this.Tag }
        catch {
            NoterErreur "Bouton « $nom »" $_
            $f.Cursor = 'Default'
            Message "Quelque chose n'a pas fonctionné. L'erreur est notée dans le journal des erreurs (au bas du Bilan de santé)."
        }
    })
    $parent.Controls.Add($b)
}

# Historique des pages, pour les boutons arrière et avant de la souris.
$script:historique = New-Object Collections.ArrayList
$script:position = -1
function NoterPage($action) {
    $vue = [pscustomobject]@{ action = $action; categorie = $script:categorie; lecon = $script:lecon; inscription = $script:inscription; recherche = $script:recherche }
    if ($script:position -ge 0) {
        $ici = $script:historique[$script:position]
        # Actualiser la page affichée n'ajoute rien à l'historique.
        if ([object]::ReferenceEquals($ici.action, $action) -and $ici.categorie -eq $vue.categorie -and $ici.lecon -eq $vue.lecon -and $ici.inscription -eq $vue.inscription -and $ici.recherche -eq $vue.recherche) { return }
    }
    while ($script:historique.Count -gt $script:position + 1) { $script:historique.RemoveAt($script:historique.Count - 1) }
    [void]$script:historique.Add($vue)
    $script:position = $script:historique.Count - 1
}
# -1 : page précédente. 1 : page suivante.
function Naviguer($sens) {
    $cible = $script:position + $sens
    if ($cible -lt 0 -or $cible -ge $script:historique.Count) { return }
    $script:position = $cible
    $vue = $script:historique[$cible]
    $script:categorie = $vue.categorie
    $script:lecon = $vue.lecon
    $script:inscription = $vue.inscription
    $script:recherche = $vue.recherche
    Page $vue.action -DeLHistorique
}

function Page($action, [switch]$DeLHistorique) {
    if (-not $DeLHistorique) { NoterPage $action }
    $zone.SuspendLayout()
    $zone.AutoScrollPosition = New-Object Drawing.Point(0, 0)   # toujours commencer en haut
    $zone.Controls.Clear()
    $f.Cursor = 'WaitCursor'
    MarquerMenu $action
    try { & $action }
    catch {
        NoterErreur 'Affichage d''une page' $_
        Texte "Erreur : $($_.Exception.Message)" 11 '#B91C1C'
    }
    $f.Cursor = 'Default'
    $zone.ResumeLayout()
    $zone.AutoScrollPosition = New-Object Drawing.Point(0, 0)
}

# Garde en bleu le bouton de la section affichée.
$script:boutonsMenu = @()
function MarquerMenu($action) {
    $choisi = $script:boutonsMenu | Where-Object { [object]::ReferenceEquals($_.page, $action) }
    if (-not $choisi) { return }
    foreach ($x in $script:boutonsMenu) { $x.bouton.BackColor = Couleur $(if ([object]::ReferenceEquals($x.page, $action)) { '#2563EB' } else { '#0F172A' }) }
}

function Etat($ok, $t) {
    if ($ok) { Texte "OK  -  $t" 11 '#15803D' } else { Texte "À VÉRIFIER  -  $t" 11 '#B45309' 'Bold' }
}

# ---------- Version de Windows et compatibilité avec Windows 11 ----------
# Chaque critère vaut $true, $false, ou $null quand on ne peut pas le savoir.
function CriteresWindows11 {
    $c = [ordered]@{}
    try { $c['Processeur 64 bits'] = (@(Get-CimInstance Win32_Processor)[0].AddressWidth -eq 64) } catch { $c['Processeur 64 bits'] = $null }
    try { $c['Mémoire de 4 Go ou plus'] = ((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory -ge 3.5GB) } catch { $c['Mémoire de 4 Go ou plus'] = $null }
    try { $c['Disque de 64 Go ou plus'] = ((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").Size -ge 60GB) } catch { $c['Disque de 64 Go ou plus'] = $null }
    $c['Démarrage UEFI avec Secure Boot possible'] = [bool](Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State')
    try {
        $tpm = @(Get-PnpDevice -Class SecurityDevices -PresentOnly -ErrorAction Stop | Where-Object { $_.FriendlyName -match 'Trusted Platform Module|TPM|plateforme sécurisée' })
        $c['Puce de sécurité TPM 2.0'] = [bool]($tpm | Where-Object { $_.FriendlyName -match '2\.0' })
    } catch { $c['Puce de sécurité TPM 2.0'] = $null }
    $c
}

# Ce que Windows a lui-même conclu, s'il a fait sa vérification.
function AvisDeWindows {
    $racine = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\TargetVersionUpgradeExperienceIndicators'
    $avis = @(Get-ChildItem $racine -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^(CO|NI|GE)' } |
        ForEach-Object { Get-ItemProperty $_.PSPath } | Where-Object { $_.UpgEx } | Sort-Object PSChildName)
    if ($avis.Count) { "$($avis[-1].UpgEx)" } else { '' }
}

function VerdictWindows11($criteres, $avis) {
    $manque = @($criteres.Keys | Where-Object { $criteres[$_] -eq $false })
    $inconnu = @($criteres.Keys | Where-Object { $null -eq $criteres[$_] })
    if ($manque.Count) { return 'non' }
    if ($avis -eq 'Red') { return 'refus' }
    if ($avis -eq 'Green' -and -not $inconnu.Count) { return 'oui' }
    'probable'
}

function SectionWindows {
    $os = Get-CimInstance Win32_OperatingSystem
    $numero = [int]$os.BuildNumber
    $edition = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue)
    $nomVersion = if ($edition.DisplayVersion) { $edition.DisplayVersion } else { $edition.ReleaseId }
    $description = "$($os.Caption), version $nomVersion (build $numero)"
    if ($numero -ge 22000) {
        Etat $true $description
        Texte 'Tu as Windows 11. Garde-le à jour avec Windows Update.' 10 '#5B6B82'
        Bouton 'Vérifier les mises à jour de Windows' { Ouvrir 'ms-settings:windowsupdate' }
        return
    }
    Etat $false $description
    if ($numero -lt 10240) {
        Texte 'Cette version de Windows n''est plus protégée. Demande de l''aide pour passer à une version récente.' 11 '#B45309'
        return
    }
    Texte 'Le soutien normal de Windows 10 a pris fin le 14 octobre 2025. Les mises à jour de sécurité prolongées (ESU), à activer dans Windows Update, vont jusqu''au 12 octobre 2027.' 10 '#5B6B82'
    $criteres = CriteresWindows11
    foreach ($k in $criteres.Keys) {
        $marque = if ($null -eq $criteres[$k]) { 'Inconnu' } elseif ($criteres[$k]) { 'Oui' } else { 'Non' }
        Texte "   $k : $marque" 10
    }
    switch (VerdictWindows11 $criteres (AvisDeWindows)) {
        'oui'      { Texte 'Recommandation : ton ordinateur est compatible. Passe à Windows 11.' 12 '#15803D' 'Bold' }
        'probable' { Texte 'Ton ordinateur semble compatible avec Windows 11. Confirme avec l''application officielle avant de continuer : le modèle du processeur compte aussi.' 12 '#15803D' 'Bold' }
        'refus'    { Texte 'Windows indique que cet ordinateur n''est pas compatible (souvent à cause du processeur). Garde Windows 10 avec les mises à jour ESU, ou prévois un remplacement.' 12 '#B45309' 'Bold' }
        'non'      { Texte 'Pas compatible pour le moment. Le TPM ou Secure Boot sont parfois seulement désactivés dans le BIOS : demande de l''aide avant d''y toucher.' 12 '#B45309' 'Bold' }
    }
    Texte 'Avant de changer de version, sauvegarde tes photos et documents.' 10 '#B45309'
    Bouton 'Application officielle « Contrôle d''intégrité du PC »' { Ouvrir 'https://aka.ms/GetPCHealthCheckApp' }
    Bouton 'Ouvrir Windows Update' { Ouvrir 'ms-settings:windowsupdate' }
}

# ---------- Logiciels et performance (lecture seulement) ----------
# Pourquoi certains types de logiciels ralentissent un ordinateur. Premier motif trouvé = celui affiché.
$causes = @(
    @('driver ?(booster|updater|easy)|pc ?(optimizer|speed|booster|cleaner)|registry ?(cleaner|fix)|advanced systemcare|reimage|restoro', 'Outil d''« optimisation » : il reste souvent actif et affiche des alertes. Plusieurs sont inutiles ; envisage de le retirer.'),
    @('mcafee|norton|avast|\bavg\b|kaspersky|bitdefender|\beset\b|malwarebytes|avira|total ?security', 'Antivirus : il vérifie les fichiers en continu. Un seul antivirus actif suffit.'),
    @('chrome|msedge|microsoft edge|firefox|brave|\bopera\b', 'Navigateur : chaque onglet et chaque extension prend de la mémoire. Ferme les onglets inutiles.'),
    @('onedrive|dropbox|google ?drive|icloud', 'Synchronisation : elle envoie et reçoit des fichiers en arrière-plan.'),
    @('teams|discord|zoom|skype|slack', 'Communication : reste souvent ouvert après la fermeture de la fenêtre.'),
    @('steam|epic ?games|battle\.net|riot|ubisoft|\bea ?app\b|\borigin\b|xbox', 'Lanceur de jeux : démarre avec Windows et télécharge des mises à jour.'),
    @('adobe|creative ?cloud|photoshop|premiere|after ?effects|autocad|resolve', 'Création (photo, vidéo, dessin) : demande beaucoup de mémoire et de processeur.'),
    @('msmpeng|antimalware', 'Microsoft Defender : une analyse est peut-être en cours. Laisse-la finir.'),
    @('tiworker|trustedinstaller|wuauclt|mousocore', 'Windows Update travaille. L''ordinateur sera plus rapide quand il aura fini.'),
    @('searchindexer|searchhost', 'Recherche Windows : classe tes fichiers, surtout après un gros changement.'),
    @('spotify', 'Musique : peu gourmand, mais peut démarrer avec Windows.'),
    @('winword|excel|powerpnt|outlook', 'Bureautique : les gros fichiers prennent de la mémoire.')
)
function CauseLenteur($nom) {
    foreach ($c in $causes) { if ($nom -match $c[0]) { return $c[1] } }
    ''
}

function AvisMemoire($totalGo, $pctUtilise) {
    if ($totalGo -lt 6) { return 'Mémoire trop juste pour Windows récent. Passer à 8 Go ou plus aiderait beaucoup, si l''ordinateur le permet.' }
    if ($pctUtilise -ge 85) { return 'La mémoire est presque pleine en ce moment. Ferme des programmes ; si ça arrive souvent, ajoute de la mémoire.' }
    if ($totalGo -lt 8) { return 'Correct pour le courriel et le Web, mais limité avec plusieurs programmes ouverts.' }
    if ($totalGo -lt 16) { return 'Suffisant pour le Web et la bureautique. 16 Go est préférable pour la vidéo, la photo ou les jeux récents.' }
    'Beaucoup de mémoire : ce n''est probablement pas elle qui ralentit.'
}

function AvisProcesseur($coeurs, $charge) {
    if ($charge -ge 80) { return 'Le processeur est très occupé en ce moment. Regarde ce qui l''utilise ci-dessous.' }
    if ($coeurs -lt 4) { return 'Processeur modeste : garde peu de programmes ouverts à la fois.' }
    'Le processeur a encore de la marge en ce moment.'
}

function LogicielsInstalles {
    $chemins = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    @(Get-ItemProperty $chemins -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and $_.SystemComponent -ne 1 -and -not $_.ParentKeyName } |
        ForEach-Object { "$($_.DisplayName)" } | Sort-Object -Unique)
}

$pagePerf = {
    Titre 'Logiciels et performance'
    Texte 'Photo de ce qui se passe maintenant. Rien n''est modifié ni désinstallé.' 10 '#5B6B82'
    Bouton 'Analyser de nouveau' { Page $pagePerf }
    $coeurs = 0
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $total = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
        $pct = [int](100 * ($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / $os.TotalVisibleMemorySize)
        Texte "Mémoire (RAM) : $total Go, utilisée à $pct %" 13 '#1D4ED8' 'Bold'
        Texte (AvisMemoire $total $pct)
    } catch { Texte 'Mémoire : impossible à lire.' }
    try {
        $cpus = @(Get-CimInstance Win32_Processor)
        $coeurs = [int]($cpus | Measure-Object NumberOfLogicalProcessors -Sum).Sum
        $charge = [int]($cpus | Measure-Object LoadPercentage -Average).Average
        Texte "Processeur : $($cpus[0].Name), utilisé à $charge %" 13 '#1D4ED8' 'Bold'
        Texte (AvisProcesseur ([int]($cpus | Measure-Object NumberOfCores -Sum).Sum) $charge)
    } catch { Texte 'Processeur : impossible à lire.' }

    Texte 'Ce qui prend le plus de mémoire' 14 '#1D4ED8' 'Bold'
    $gros = @(Get-Process | Group-Object ProcessName | ForEach-Object { [pscustomobject]@{ nom = $_.Name; mo = [math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB) } } | Sort-Object mo -Descending | Select-Object -First 8)
    foreach ($p in $gros) {
        Texte "$($p.nom) : environ $($p.mo) Mo" 11 '#1F2937' 'Bold'
        $cause = CauseLenteur $p.nom
        if ($cause) { Texte $cause 9 '#5B6B82' }
    }

    Texte 'Ce qui utilise le processeur en ce moment' 14 '#1D4ED8' 'Bold'
    try {
        $actifs = @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process | Where-Object { $_.Name -notmatch '^(_Total|Idle)$' } |
            ForEach-Object { [pscustomobject]@{ nom = ($_.Name -replace '#\d+$', ''); pct = $_.PercentProcessorTime / [math]::Max($coeurs, 1) } } |
            Group-Object nom | ForEach-Object { [pscustomobject]@{ nom = $_.Name; pct = [int]($_.Group | Measure-Object pct -Sum).Sum } } |
            Where-Object { $_.pct -ge 5 } | Sort-Object pct -Descending | Select-Object -First 5)
        if (-not $actifs.Count) { Texte 'Aucun programme ne l''utilise beaucoup.' 10 '#5B6B82' }
        foreach ($p in $actifs) {
            Texte "$($p.nom) : environ $($p.pct) %" 11 '#1F2937' 'Bold'
            $cause = CauseLenteur $p.nom
            if ($cause) { Texte $cause 9 '#5B6B82' }
        }
    } catch { Texte 'Impossible à lire.' 10 '#5B6B82' }

    $installes = @(LogicielsInstalles)
    Texte "Logiciels installés qui peuvent ralentir ($($installes.Count) logiciels analysés)" 14 '#1D4ED8' 'Bold'
    $signales = @($installes | Where-Object { CauseLenteur $_ })
    if (-not $signales.Count) { Texte 'Aucun logiciel reconnu comme gourmand.' 10 '#5B6B82' }
    foreach ($n in $signales) {
        Texte $n 11 '#1F2937' 'Bold'
        Texte (CauseLenteur $n) 9 '#5B6B82'
    }
    Texte 'Ne désinstalle pas un logiciel que tu ne connais pas : demande de l''aide avant.' 10 '#B45309'
    Bouton 'Programmes qui démarrent avec Windows' { Ouvrir 'ms-settings:startupapps' }
    Bouton 'Désinstaller un programme' { Ouvrir 'ms-settings:appsfeatures' }
}

# ---------- Bilan de santé (lecture seulement) ----------
# Chaque constat : ok ($true, $false, ou $null si illisible), texte, et conseil quand ce n'est pas ok.
function Constat($ok, $texte, $conseil = '') { [pscustomobject]@{ ok = $ok; texte = $texte; conseil = $conseil } }
function ConstatsSante {
    try {
        $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
        $pct = [int](100 * $c.FreeSpace / $c.Size)
        Constat ($pct -gt 10) "Espace libre sur C: : $(Go $c.FreeSpace) Go sur $(Go $c.Size) Go ($pct %)" 'Libère de l''espace : vide la corbeille, retire les programmes inutiles et déplace les vidéos.'
    } catch { NoterErreur 'Bilan : espace disque' $_; Constat $null 'Espace du disque : impossible à lire.' }
    try {
        foreach ($d in Get-PhysicalDisk) {
            $conseil = if ($d.HealthStatus -ne 'Healthy') { 'Sauvegarde tes fichiers dès maintenant et fais vérifier ce disque.' } else { 'Un disque SSD rendrait l''ordinateur beaucoup plus rapide.' }
            Constat (($d.MediaType -ne 'HDD') -and ($d.HealthStatus -eq 'Healthy')) "Disque $($d.FriendlyName) : type $($d.MediaType), état $($d.HealthStatus)" $conseil
        }
    } catch { NoterErreur 'Bilan : type de disque' $_; Constat $null 'Type de disque : impossible à lire.' }
    try {
        $ram = Go (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory
        Constat ($ram -ge 8) "Mémoire : $ram Go (8 Go ou plus est recommandé)" 'Ajouter de la mémoire aiderait quand plusieurs programmes sont ouverts.'
    } catch { NoterErreur 'Bilan : mémoire' $_; Constat $null 'Mémoire : impossible à lire.' }
    try {
        $av = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct)
        Constat ($av.Count -gt 0) "Antivirus détecté : $(($av.displayName | Select-Object -Unique) -join ', ')" 'Active Microsoft Defender dans Sécurité Windows.'
    } catch { NoterErreur 'Bilan : antivirus' $_; Constat $null 'Antivirus : impossible à lire.' }
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $jours = [int]((Get-Date) - $os.LastBootUpTime).TotalDays
        Constat ($jours -lt 7) "Dernier redémarrage complet : il y a $jours jour(s)" 'Utilise « Redémarrer » (et non « Arrêter ») environ une fois par semaine.'
    } catch { NoterErreur 'Bilan : redémarrage' $_; Constat $null 'Dernier redémarrage : impossible à lire.' }
}

# ---------- Rapport de santé à imprimer ou enregistrer en PDF ----------
function Html($t) { [System.Net.WebUtility]::HtmlEncode("$t") }
function HtmlRapport($infos, $constats, $logo) {
    $lignes = foreach ($i in $infos.Keys) { "<tr><th>$(Html $i)</th><td>$(Html $infos[$i])</td></tr>" }
    $points = foreach ($c in $constats) {
        $classe = if ($null -eq $c.ok) { 'inconnu' } elseif ($c.ok) { 'ok' } else { 'voir' }
        $mot = @{ ok = 'OK'; voir = 'À vérifier'; inconnu = 'Inconnu' }[$classe]
        $conseil = if ($classe -eq 'voir' -and $c.conseil) { "<div class='conseil'>$(Html $c.conseil)</div>" } else { '' }
        "<tr><td class='$classe'>$mot</td><td>$(Html $c.texte)$conseil</td></tr>"
    }
    $image = if ($logo) { "<img src='data:image/png;base64,$logo' alt=''>" } else { '' }
@"
<!DOCTYPE html>
<html lang="fr-CA"><head><meta charset="utf-8"><title>Rapport de santé RépareToi</title>
<style>
body{font-family:'Segoe UI',Arial,sans-serif;color:#1f2937;max-width:720px;margin:24px auto;padding:0 16px;font-size:14px}
header{display:flex;align-items:center;gap:14px;border-bottom:3px solid #2563eb;padding-bottom:12px}
header img{width:56px;height:56px}
h1{margin:0;font-size:22px;color:#0f172a}
h2{font-size:15px;color:#1d4ed8;margin:22px 0 6px}
table{width:100%;border-collapse:collapse}
th,td{text-align:left;padding:7px 8px;border-bottom:1px solid #e2e8f0;vertical-align:top}
th{width:170px;font-weight:600}
td.ok,td.voir,td.inconnu{width:90px;font-weight:700}
.ok{color:#15803d}.voir{color:#b45309}.inconnu{color:#5b6b82}
.conseil{color:#5b6b82;margin-top:3px}
.notes{border:1px solid #cbd5e1;border-radius:6px;height:110px}
footer{margin-top:24px;font-size:12px;color:#5b6b82}
button{margin-top:16px;padding:9px 18px;background:#2563eb;color:#fff;border:0;border-radius:6px;cursor:pointer}
@media print{button{display:none}body{margin:0}}
</style></head><body>
<header>$image<div><h1>Rapport de santé de l'ordinateur</h1><div>RépareToi $(Html $version)</div></div></header>
<button onclick="window.print()">Imprimer ou enregistrer en PDF</button>
<h2>Ordinateur</h2><table>$($lignes -join "`n")</table>
<h2>Résultats</h2><table>$($points -join "`n")</table>
<h2>Notes du technicien</h2><div class="notes"></div>
<footer>RSL Informatique &middot; service@rslinformatique.ca<br>Ce rapport décrit l'état de l'ordinateur au moment de sa création. Il ne remplace pas une vérification complète.</footer>
</body></html>
"@
}

function CreerRapport {
    $f.Cursor = 'WaitCursor'
    $infos = [ordered]@{ 'Date' = (Get-Date -Format 'yyyy-MM-dd HH:mm'); 'Nom de l''ordinateur' = $env:COMPUTERNAME }
    try { $cs = Get-CimInstance Win32_ComputerSystem; $infos['Modèle'] = "$($cs.Manufacturer) $($cs.Model)" } catch { NoterErreur 'Rapport : modèle' $_ }
    try { $infos['Processeur'] = @(Get-CimInstance Win32_Processor)[0].Name } catch { NoterErreur 'Rapport : processeur' $_ }
    $constats = @(ConstatsSante)
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $infos['Windows'] = "$($os.Caption) (build $($os.BuildNumber))"
        $n = [int]$os.BuildNumber
        if ($n -ge 22000) { $constats += Constat $true 'Windows 11' }
        else {
            $conseil = 'Vérifie la compatibilité avec Windows 11 dans le Bilan de santé. Sinon, active les mises à jour prolongées (ESU).'
            if ($n -ge 10240) {
                $conseil = switch (VerdictWindows11 (CriteresWindows11) (AvisDeWindows)) {
                    'oui'      { 'Cet ordinateur est compatible : passe à Windows 11.' }
                    'probable' { 'Semble compatible avec Windows 11 : à confirmer avec l''application officielle.' }
                    default    { 'Pas compatible pour le moment : active les mises à jour prolongées (ESU) ou prévois un remplacement.' }
                }
            }
            $constats += Constat $false "$($os.Caption) : le soutien normal est terminé" $conseil
        }
    } catch { NoterErreur 'Rapport : Windows' $_ }
    $logo = ''
    try { $logo = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $dossier 'logo.png'))) } catch { }
    $destination = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'RepareToi'
    [void](New-Item -ItemType Directory -Path $destination -Force -ErrorAction Stop)
    $fichier = Join-Path $destination "Rapport-sante-$(Get-Date -Format 'yyyy-MM-dd-HHmm').html"
    Set-Content -LiteralPath $fichier -Value (HtmlRapport $infos $constats $logo) -Encoding UTF8 -ErrorAction Stop
    $f.Cursor = 'Default'
    Ouvrir $fichier
}

$pageJournal = {
    Titre 'Journal des erreurs'
    Texte 'Quand quelque chose ne fonctionne pas, RépareToi le note ici. Rien n''est envoyé automatiquement : c''est toi qui choisis de transmettre le fichier.' 10 '#5B6B82'
    if (-not (Test-Path -LiteralPath $fichierJournal)) { Texte 'Aucune erreur notée. Tout va bien.' 11 '#15803D' }
    else {
        Texte ((Get-Content -LiteralPath $fichierJournal -Encoding UTF8 -Tail 15) -join "`n") 9
        Bouton 'Enregistrer une copie sur le Bureau' {
            $copie = Join-Path ([Environment]::GetFolderPath('Desktop')) 'RepareToi-journal.txt'
            Copy-Item -LiteralPath $fichierJournal -Destination $copie -Force -ErrorAction Stop
            Message 'Le fichier RepareToi-journal.txt est sur ton Bureau. Tu peux le joindre à un courriel à service@rslinformatique.ca.'
        }
        Bouton 'Effacer le journal' { Remove-Item -LiteralPath $fichierJournal -Force; Page $pageJournal }
    }
    Bouton 'Retour au bilan de santé' { Page $pageBilan }
}

# ---------- Statistique anonyme : seulement si la personne accepte ----------
$fichierStats = Join-Path (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'RepareToi') 'statistique.json'
function LireStats { try { Get-Content -LiteralPath $fichierStats -Raw -ErrorAction Stop | ConvertFrom-Json } catch { $null } }
function EcrireStats($accepte, $id, $envoi) {
    [void](New-Item -ItemType Directory -Path (Split-Path $fichierStats) -Force)
    [pscustomobject]@{ accepte = [bool]$accepte; id = "$id"; envoi = "$envoi" } | ConvertTo-Json | Set-Content -LiteralPath $fichierStats -Encoding UTF8
}
# Au plus une fois par jour (et après une mise à jour) : un numéro au hasard, la version et la date.
function EnvoyerStatistique {
    $s = LireStats
    if (-not $s -or -not $s.accepte) { return }
    $envoi = "$(Get-Date -Format 'yyyy-MM-dd') $build"
    if ($s.envoi -eq $envoi) { return }
    try {
        $corps = @{ version = $build; vu = @{ '.sv' = 'timestamp' } } | ConvertTo-Json -Compress
        [void](Invoke-RestMethod -Method Put -Uri "$base/usageLogiciel/$($s.id).json" -Body $corps -ContentType 'application/json' -TimeoutSec 6)
        EcrireStats $true $s.id $envoi
    } catch { }   # sans Internet : on réessaiera plus tard
}
function ChoisirStatistique($accepte) {
    $s = LireStats
    $id = if ($s -and $s.id) { $s.id } else { [guid]::NewGuid().ToString('N') }
    if ($accepte) { EcrireStats $true $id ''; EnvoyerStatistique }
    else {
        # Retirer aussi ce qui avait déjà été envoyé.
        if ($s -and $s.accepte) { try { [void](Invoke-RestMethod -Method Delete -Uri "$base/usageLogiciel/$id.json" -TimeoutSec 6) } catch { } }
        EcrireStats $false $id ''
    }
}
function DemanderStatistique {
    if (LireStats) { return }
    ChoisirStatistique (Confirmer "Veux-tu aider à améliorer RépareToi ?`n`nUne fois par jour, le programme enverrait seulement un numéro créé au hasard, sa version et la date. Aucun nom, courriel ni information sur tes fichiers.`n`nTu peux changer d'avis au bas du Bilan de santé.")
}

$pageBilan = {
    Titre 'Bilan de santé'
    Texte 'Ce bilan regarde seulement. Il ne change rien sur ton ordinateur.' 10 '#5B6B82'
    foreach ($c in ConstatsSante) { if ($null -eq $c.ok) { Texte $c.texte } else { Etat $c.ok $c.texte } }
    Texte 'Version de Windows' 14 '#1D4ED8' 'Bold'
    try { SectionWindows } catch { Texte 'Version de Windows : impossible à lire.' }
    Bouton 'C''est quoi mon ordi ? (détails et envoi au compte)' {
        $suite = if (SessionValide) { ' -Connecte' } else { '' }
        Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File `"$dossier\MonOrdi.ps1`"$suite"
    }
    Bouton 'Créer le rapport de santé (imprimer ou PDF)' { CreerRapport }
    Bouton 'Scanner les logiciels et la performance' { Page $pagePerf }
    Bouton 'Voir les solutions : ordinateur lent' { Ouvrir ($site + '#/ordinateur-lent') }
    Bouton 'Un problème avec RépareToi ? Journal des erreurs' { Page $pageJournal }
    $s = LireStats
    $etatStats = if ($s -and $s.accepte) { 'activée' } else { 'désactivée' }
    Bouton "Statistique anonyme : $etatStats (changer)" {
        $s = LireStats
        ChoisirStatistique (-not ($s -and $s.accepte))
        Page $pageBilan
    }
}

# ---------- Analyses ----------
$pageScan = {
    Titre 'Analyser mon ordinateur'
    Texte 'L''avancement s''affiche dans une fenêtre RépareToi. Une analyse peut rester silencieuse plusieurs minutes.' 10 '#5B6B82'
    Bouton 'Analyse antivirus rapide (Microsoft Defender)' {
        Executer 'Analyse antivirus rapide' 'Write-Host "Analyse rapide en cours..."; try { Start-MpScan -ScanType QuickScan -ErrorAction Stop; Write-Host "Terminé. Ouvre Sécurité Windows pour voir le résultat." } catch { Write-Host "Defender ne peut pas analyser. Si tu as un autre antivirus, utilise le sien." }'
    }
    Bouton 'Analyse antivirus complète (peut durer des heures)' {
        if (Confirmer 'L''analyse complète peut durer plusieurs heures. Commencer ?') {
            Executer 'Analyse antivirus complète' 'Write-Host "Analyse complète en cours..."; try { Start-MpScan -ScanType FullScan -ErrorAction Stop; Write-Host "Terminé." } catch { Write-Host "Defender ne peut pas analyser. Si tu as un autre antivirus, utilise le sien." }'
        }
    }
    Bouton 'Publiciels : page officielle d''AdwCleaner' { Ouvrir 'https://www.malwarebytes.com/adwcleaner' }
    Bouton 'Vérifier les fichiers de Windows (administrateur)' {
        if (Confirmer 'Windows va vérifier et réparer ses propres fichiers. Cela peut prendre 30 minutes. Continuer ?') { Executer 'Vérification des fichiers de Windows' 'sfc /scannow' -Admin -encodage 'Unicode' }
    }
    Bouton 'Vérifier le disque C: (administrateur)' { Executer 'Vérification du disque C:' 'chkdsk C: /scan' -Admin }
    Bouton 'Ouvrir Sécurité Windows' { Ouvrir 'windowsdefender:' }
    Bouton 'Scanner les périphériques et les pilotes' { Page $pagePilotes }
}

# ---------- Mises à jour ----------
# Alimentation : sur le secteur ou sur la batterie.
function EtatAlimentation($p) {
    $pct = if ($p.BatteryLifePercent -ge 0 -and $p.BatteryLifePercent -le 1) { " ($([int](100 * $p.BatteryLifePercent)) %)" } else { '' }
    if ("$($p.BatteryChargeStatus)" -match 'NoSystemBattery') { return @{ texte = 'Alimentation : branché (aucune batterie détectée).'; couleur = '#15803D' } }
    switch ("$($p.PowerLineStatus)") {
        'Online'  { @{ texte = "Alimentation : branché au courant$pct."; couleur = '#15803D' } }
        'Offline' { @{ texte = "Alimentation : sur la batterie$pct. Branche l'ordinateur avant de faire les mises à jour."; couleur = '#B45309' } }
        default   { @{ texte = 'Alimentation : impossible à déterminer.'; couleur = '#5B6B82' } }
    }
}
function RafraichirAlimentation {
    if (-not $script:pile -or -not $script:pile.Parent) { return }
    $etatPile = EtatAlimentation ([Windows.Forms.SystemInformation]::PowerStatus)
    $script:pile.Text = $etatPile.texte
    $script:pile.ForeColor = Couleur $etatPile.couleur
}
# L'indicateur suit le branchement ou le débranchement pendant qu'on regarde la page.
$minuteriePile = New-Object Windows.Forms.Timer
$minuteriePile.Interval = 3000
$minuteriePile.Add_Tick({ RafraichirAlimentation })
$minuteriePile.Start()

$pageMaj = {
    Titre 'Mises à jour'
    Texte 'Alimentation : vérification...' 12 '#5B6B82' 'Bold'
    $script:pile = $zone.Controls[$zone.Controls.Count - 1]
    RafraichirAlimentation
    Texte 'Branche ton ordinateur portable et enregistre ton travail avant de commencer.' 10 '#5B6B82'
    Bouton 'Ouvrir Windows Update' { Ouvrir 'ms-settings:windowsupdate' }
    Bouton 'Voir les programmes à mettre à jour' {
        if (Get-Command winget -ErrorAction SilentlyContinue) { Executer 'Programmes à mettre à jour' 'winget upgrade --accept-source-agreements' -encodage 'UTF8' }
        else { Message 'L''outil winget n''est pas installé. Installe « Programme d''installation d''application » depuis le Microsoft Store.' }
    }
    Bouton 'Mettre à jour tous les programmes' {
        if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Message 'L''outil winget n''est pas installé.' }
        elseif (Confirmer 'Tous les programmes de la liste seront mis à jour. Ferme-les avant. En continuant, tu acceptes les conditions de ces programmes. Continuer ?') { Executer 'Mise à jour des programmes' 'winget upgrade --all --accept-source-agreements --accept-package-agreements' -encodage 'UTF8' }
    }
}

# ---------- Pilotes ----------
# Identifiant matériel (celui que Windows utilise pour reconnaître un appareil).
function IdMateriel($id) {
    if ($id -match '^(PCI\\VEN_[0-9A-F]{4}&DEV_[0-9A-F]{4}|USB\\VID_[0-9A-F]{4}&PID_[0-9A-F]{4}|HDAUDIO\\FUNC_[0-9A-F]{2}&VEN_[0-9A-F]{4}&DEV_[0-9A-F]{4})') { $matches[1] } else { '' }
}

# Page officielle du fabricant de la pièce, quand on le reconnaît.
function SiteFabricant($id, $nom) {
    $code = if ($id -match '(VEN|VID)_([0-9A-F]{4})') { $matches[2] } else { '' }
    switch ($code) {
        '10DE' { return 'https://www.nvidia.com/Download/index.aspx' }
        '1002' { return 'https://www.amd.com/en/support' }
        '1022' { return 'https://www.amd.com/en/support' }
        '8086' { return 'https://www.intel.com/content/www/us/en/support/detect.html' }
        '8087' { return 'https://www.intel.com/content/www/us/en/support/detect.html' }
        '10EC' { return 'https://www.realtek.com/' }
        '046D' { return 'https://support.logi.com' }
        '1532' { return 'https://support.razer.com' }
        '04F9' { return 'https://support.brother.com' }
        '04A9' { return 'https://www.canon.ca' }
        '04B8' { return 'https://epson.ca' }
        '03F0' { return 'https://support.hp.com' }
    }
    switch -Regex ($nom) {
        'Brother' { return 'https://support.brother.com' }
        'Canon' { return 'https://www.canon.ca' }
        'Epson' { return 'https://epson.ca' }
        '\bHP\b|Hewlett' { return 'https://support.hp.com' }
        'Lexmark' { return 'https://support.lexmark.com' }
        'Xerox' { return 'https://www.support.xerox.com' }
    }
    ''
}

function Lien($t, $url, $parent) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $t
    $b.Size = New-Object Drawing.Size(270, 34)
    $b.FlatStyle = 'Flat'
    $b.ForeColor = Couleur '#1D4ED8'
    $b.Font = Police 9 'Bold'
    $b.Tag = $url
    $b.Add_Click({ Ouvrir $this.Tag })
    $parent.Controls.Add($b)
}

# Pourquoi un pilote à jour compte, selon le type d'appareil.
$pourquoi = @{
    DISPLAY   = 'Corrige les écrans noirs, les saccades et les plantages en vidéo ou en jeu, et ferme des failles de sécurité.'
    NET       = 'Aide à éviter les coupures de connexion et la lenteur, et ferme des failles de sécurité.'
    MEDIA     = 'Aide à régler l''absence de son, les grésillements et les problèmes de micro.'
    BLUETOOTH = 'Aide les écouteurs, souris et claviers sans fil à rester connectés, et ferme des failles de sécurité.'
    CAMERA    = 'Aide la caméra à fonctionner dans les appels vidéo, surtout après une mise à jour de Windows.'
    IMAGE     = 'Aide la caméra ou le numériseur à être reconnu, surtout après une mise à jour de Windows.'
    Imprimante = 'Aide à éviter les impressions bloquées et les fonctions manquantes, comme le numériseur ou le recto verso.'
    Erreur    = 'Sans un bon pilote, cet appareil peut fonctionner à moitié ou pas du tout.'
}

function Appareil($nom, $detail, $id, $erreur, $raison) {
    if ($erreur) { Texte "À VÉRIFIER  -  $nom" 11 '#B45309' 'Bold' } else { Texte $nom 11 '#1F2937' 'Bold' }
    if ($detail) { Texte $detail 9 '#5B6B82' }
    if ($raison) { Texte "Pourquoi le garder à jour : $raison" 9 '#1F2937' }
    $rangee = New-Object Windows.Forms.FlowLayoutPanel
    $rangee.AutoSize = $true
    $rangee.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 14)
    $url = SiteFabricant $id $nom
    if ($url) { Lien 'Site du fabricant' $url $rangee }
    $materiel = IdMateriel $id
    if ($materiel) { Lien 'Catalogue Microsoft Update' ('https://www.catalog.update.microsoft.com/Search.aspx?q=' + [uri]::EscapeDataString($materiel)) $rangee }
    if ($rangee.Controls.Count) { $zone.Controls.Add($rangee) }
}

# Recherche, parmi les pilotes de Windows Update, ceux qui sont offerts pour CET ordinateur.
$cherchePilotes = @'
try {
    Write-Output "Recherche auprès de Windows Update (quelques minutes)..."
    $session = New-Object -ComObject Microsoft.Update.Session
    $trouves = $session.CreateUpdateSearcher().Search("IsInstalled=0 and Type='Driver' and IsHidden=0").Updates
    if ($trouves.Count -eq 0) { Write-Output "Windows Update ne propose aucun nouveau pilote pour cet ordinateur." }
    else {
        Write-Output "$($trouves.Count) pilote(s) proposé(s) :"
        foreach ($p in $trouves) { Write-Output " - $($p.Title)" }
        Write-Output "Pour les installer, ferme cette fenêtre et clique sur « Télécharger et installer »."
    }
} catch { Write-Output "La recherche n'a pas fonctionné : $($_.Exception.Message)" }
'@

$installePilotes = @'
try {
    Write-Output "Création d'un point de restauration..."
    try { Checkpoint-Computer -Description "RépareToi avant pilotes" -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction Stop -WarningAction Stop; Write-Output "Point de restauration créé." }
    catch { Write-Output "Aucun nouveau point de restauration (protection désactivée ou point déjà récent)." }
    Write-Output "Recherche des pilotes..."
    $session = New-Object -ComObject Microsoft.Update.Session
    $trouves = $session.CreateUpdateSearcher().Search("IsInstalled=0 and Type='Driver' and IsHidden=0").Updates
    $choisis = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($p in $trouves) {
        if ($p.InstallationBehavior.CanRequestUserInput) { Write-Output "Ignoré (à installer par Windows Update) : $($p.Title)"; continue }
        if (-not $p.EulaAccepted) { $p.AcceptEula() }
        [void]$choisis.Add($p)
    }
    if ($choisis.Count -eq 0) { Write-Output "Aucun pilote à installer." }
    else {
        Write-Output "Téléchargement de $($choisis.Count) pilote(s)..."
        $t = $session.CreateUpdateDownloader(); $t.Updates = $choisis; [void]$t.Download()
        Write-Output "Installation..."
        $i = $session.CreateUpdateInstaller(); $i.Updates = $choisis; $r = $i.Install()
        for ($n = 0; $n -lt $choisis.Count; $n++) {
            $ok = if ($r.GetUpdateResult($n).ResultCode -eq 2) { "Installé" } else { "Non installé" }
            Write-Output "$ok : $($choisis.Item($n).Title)"
        }
        if ($r.RebootRequired) { Write-Output "Redémarre ton ordinateur pour terminer." }
    }
} catch { Write-Output "L'installation n'a pas fonctionné : $($_.Exception.Message)" }
'@

# Outils officiels qui analysent, téléchargent et installent les pilotes de leur marque.
function OutilsOfficiels($fabricant, $identifiants) {
    $liste = @()
    if ($fabricant -match 'Dell') { $liste += @{ nom = 'Dell Command | Update'; id = 'Dell.CommandUpdate'; url = 'https://www.dell.com/support' } }
    if ($fabricant -match 'Lenovo') { $liste += @{ nom = 'Lenovo System Update'; id = 'Lenovo.SystemUpdate'; url = 'https://pcsupport.lenovo.com' } }
    if ($fabricant -match 'HP|Hewlett') { $liste += @{ nom = 'HP Support Assistant'; id = ''; url = 'https://support.hp.com' } }
    if ($identifiants -match 'VEN_8086') { $liste += @{ nom = 'Intel Driver & Support Assistant'; id = 'Intel.IntelDriverAndSupportAssistant'; url = 'https://www.intel.com/content/www/us/en/support/detect.html' } }
    if ($identifiants -match 'VEN_10DE') { $liste += @{ nom = 'Application NVIDIA'; id = ''; url = 'https://www.nvidia.com/Download/index.aspx' } }
    if ($identifiants -match 'VEN_1002') { $liste += @{ nom = 'Logiciel AMD'; id = ''; url = 'https://www.amd.com/en/support' } }
    $liste
}

$pagePilotes = {
    Titre 'Périphériques et pilotes'
    $s = Get-CimInstance Win32_ComputerSystem
    $serie = (Get-CimInstance Win32_BIOS).SerialNumber
    $carte = Get-CimInstance Win32_BaseBoard
    Texte "Ordinateur : $($s.Manufacturer) $($s.Model)`nNuméro de série : $serie`nCarte mère : $($carte.Manufacturer) $($carte.Product)"
    $script:serie = $serie
    Bouton 'Copier le numéro de série' { if ($script:serie) { [Windows.Forms.Clipboard]::SetText($script:serie) } }
    $script:support = switch -Regex ($s.Manufacturer) {
        'Dell' { 'https://www.dell.com/support'; break }
        'HP|Hewlett' { 'https://support.hp.com'; break }
        'Lenovo' { 'https://pcsupport.lenovo.com'; break }
        'ASUS' { 'https://www.asus.com/support/'; break }
        'Acer' { 'https://www.acer.com/support'; break }
        'Micro-Star|MSI' { 'https://www.msi.com/support'; break }
        'Microsoft' { 'https://support.microsoft.com/surface'; break }
        default { '' }
    }
    if ($script:support) { Bouton 'Page de soutien officielle du fabricant' { Ouvrir $script:support } }
    else { Texte 'Fabricant non reconnu. Si c''est un ordinateur assemblé, cherche le modèle de la carte mère sur le site de son fabricant.' }
    Bouton 'Pilotes proposés par Windows (mises à jour facultatives)' { Ouvrir 'ms-settings:windowsupdate-optionalupdates' }
    Bouton 'Ouvrir le Gestionnaire de périphériques' { Ouvrir 'devmgmt.msc' }
    Texte 'Outils officiels pour cet ordinateur' 15 '#1D4ED8' 'Bold'
    $pieces = @(Get-CimInstance Win32_PnPEntity | ForEach-Object { $_.PNPDeviceID } | Where-Object { $_ -match '^PCI' })
    $script:outils = @{}
    $trouves = @(OutilsOfficiels $s.Manufacturer $pieces)
    if (-not $trouves.Count) { Texte 'Aucun outil officiel reconnu pour ce modèle. Utilise Windows Update ci-dessous.' 10 '#5B6B82' }
    else { Texte 'Ces outils viennent du fabricant. Ils analysent l''ordinateur, puis téléchargent et installent les pilotes qui conviennent. Après l''installation, ouvre-les depuis le menu Démarrer.' 10 '#5B6B82' }
    foreach ($o in $trouves) {
        $titre = if ($o.id) { "Installer $($o.nom)" } else { "Page officielle : $($o.nom)" }
        $titre = $titre.Replace('&', '&&')
        $script:outils[$titre] = $o
        Bouton $titre {
            $choix = $script:outils[$this.Text]
            if (-not $choix.id -or -not (Get-Command winget -ErrorAction SilentlyContinue)) { Ouvrir $choix.url; return }
            if (Confirmer "Installer $($choix.nom) ? En continuant, tu acceptes ses conditions d'utilisation.") {
                Executer "Installation : $($choix.nom)" (CommandeInstallation (, @('', $choix.nom, $choix.id, $choix.url))) -encodage 'UTF8'
            }
        }
    }
    Texte 'Nouvelles versions' 15 '#1D4ED8' 'Bold'
    Texte 'Windows Update vérifie quels pilotes il offre pour ton ordinateur. Le fabricant peut parfois en avoir de plus récents sur son site.' 10 '#5B6B82'
    Bouton 'Chercher de nouveaux pilotes' { Executer 'Recherche de nouveaux pilotes' $cherchePilotes -encodage 'UTF8' }
    Bouton 'Télécharger et installer (administrateur)' {
        if (Confirmer 'Les pilotes proposés par Windows Update seront téléchargés et installés. Enregistre ton travail et branche ton portable. L''écran peut clignoter. Tu acceptes les conditions de ces pilotes. Continuer ?') {
            Executer 'Installation des pilotes' $installePilotes -Admin -encodage 'UTF8'
        }
    }
    Texte 'Périphériques' 15 '#1D4ED8' 'Bold'
    Texte 'Utilise d''abord la page du fabricant de l''ordinateur et Windows Update. Les liens ci-dessous servent si un appareil ne fonctionne pas. Le programme ne peut pas savoir s''il existe une version plus récente.' 10 '#5B6B82'
    $pilotes = @(Get-CimInstance Win32_PnPSignedDriver)
    $problemes = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 })
    if ($problemes.Count -eq 0) { Etat $true 'Windows ne signale aucun appareil en erreur.' }
    foreach ($a in $problemes) {
        $nom = if ($a.Name) { $a.Name } else { 'Appareil inconnu' }
        Appareil $nom "Code d'erreur Windows : $($a.ConfigManagerErrorCode)" $a.PNPDeviceID $true $pourquoi.Erreur
    }
    $categories = [ordered]@{ DISPLAY = 'Carte graphique'; NET = 'Réseau'; MEDIA = 'Son'; BLUETOOTH = 'Bluetooth'; CAMERA = 'Caméra'; IMAGE = 'Caméra ou numériseur' }
    $enErreur = @($problemes.PNPDeviceID)
    foreach ($c in $categories.Keys) {
        $liste = @($pilotes | Where-Object { $_.DeviceClass -eq $c -and $_.DeviceID -match '^(PCI|USB|HDAUDIO)\\' -and $enErreur -notcontains $_.DeviceID } | Sort-Object DeviceName -Unique)
        foreach ($a in $liste) {
            $date = if ($a.DriverDate) { ' du ' + $a.DriverDate.ToString('yyyy-MM-dd') } else { '' }
            Appareil $a.DeviceName "$($categories[$c])  -  pilote $($a.DriverVersion)$date" $a.DeviceID $false $pourquoi[$c]
        }
    }
    $imprimantes = @(Get-CimInstance Win32_Printer | Where-Object { $_.Name -notmatch 'PDF|XPS|Fax|OneNote' })
    foreach ($i in $imprimantes) { Appareil $i.Name "Imprimante  -  $($i.DriverName)" '' $false $pourquoi.Imprimante }
    Texte 'Évite les programmes « mise à jour de pilotes » trouvés sur Internet. Prends les pilotes chez le fabricant ou par Windows.' 10 '#B45309'
}

# ---------- Entretien ----------
$pageEntretien = {
    Titre 'Réparer et faire de la place'
    Bouton 'Internet : vider le cache DNS' { Executer 'Cache DNS' 'ipconfig /flushdns' }
    Bouton 'Internet : réinitialiser le réseau (administrateur)' {
        if (Confirmer 'La connexion réseau sera réinitialisée et tu devras redémarrer. Les réglages réseau particuliers (VPN, IP fixe) peuvent être à refaire. Continuer ?') {
            Executer 'Réinitialisation du réseau' 'netsh winsock reset; netsh int ip reset; Write-Host "Redémarre ton ordinateur."' -Admin
        }
    }
    Bouton 'Supprimer les fichiers temporaires' {
        $vieux = @(Get-ChildItem $env:TEMP -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-2) })
        $mo = [math]::Round(($vieux | Measure-Object Length -Sum).Sum / 1MB)
        if ($vieux.Count -eq 0) { Message 'Aucun fichier temporaire de plus de 2 jours.' }
        elseif (Confirmer "$($vieux.Count) fichiers temporaires de plus de 2 jours ($mo Mo). Les supprimer ?") {
            $vieux | Remove-Item -Force -ErrorAction SilentlyContinue
            Message 'Nettoyage terminé. Les fichiers en cours d''utilisation ont été gardés.'
        }
    }
    Bouton 'Ouvrir les réglages de stockage' { Ouvrir 'ms-settings:storagesense' }
    Bouton 'Programmes qui démarrent avec Windows' { Ouvrir 'ms-settings:startupapps' }
}

# ---------- Logiciels (installation groupée avec winget, l'outil de Microsoft) ----------
$logiciels = @(
    @('Navigateurs', 'Google Chrome', 'Google.Chrome', 'https://www.google.com/chrome/'),
    @('Navigateurs', 'Mozilla Firefox', 'Mozilla.Firefox', 'https://www.mozilla.org/fr/firefox/'),
    @('Navigateurs', 'Brave', 'Brave.Brave', 'https://brave.com/fr/'),
    @('Documents', 'LibreOffice (bureautique gratuite)', 'TheDocumentFoundation.LibreOffice', 'https://fr.libreoffice.org/'),
    @('Documents', 'Adobe Acrobat Reader (PDF)', 'Adobe.Acrobat.Reader.64-bit', 'https://get.adobe.com/fr/reader/'),
    @('Documents', 'Notepad++', 'Notepad++.Notepad++', 'https://notepad-plus-plus.org/'),
    @('Musique et vidéo', 'VLC', 'VideoLAN.VLC', 'https://www.videolan.org/vlc/'),
    @('Musique et vidéo', 'Spotify', 'Spotify.Spotify', 'https://www.spotify.com/'),
    @('Communication', 'Zoom', 'Zoom.Zoom', 'https://zoom.us/download'),
    @('Communication', 'Discord', 'Discord.Discord', 'https://discord.com/'),
    @('Communication', 'Thunderbird (courriel)', 'Mozilla.Thunderbird', 'https://www.thunderbird.net/fr/'),
    @('Outils et sécurité', '7-Zip (fichiers compressés)', '7zip.7zip', 'https://7-zip.org'),
    @('Outils et sécurité', 'Bitwarden (mots de passe)', 'Bitwarden.Bitwarden', 'https://bitwarden.com/download/'),
    @('Outils et sécurité', 'Malwarebytes (antivirus, version gratuite limitée)', 'Malwarebytes.Malwarebytes', 'https://www.malwarebytes.com/'),
    @('Outils et sécurité', 'CrystalDiskInfo (santé du disque)', 'CrystalDewWorld.CrystalDiskInfo', 'https://crystalmark.info/en/software/crystaldiskinfo/')
)

function CommandeInstallation($choisis) {
    $liste = ($choisis | ForEach-Object { "@('$($_[2])','$($_[1].Replace("'", "''"))')" }) -join ','
    @"
foreach (`$a in @($(if ($choisis.Count -eq 1) { ',' })$liste)) {
    Write-Output "Installation de `$(`$a[1])..."
    winget install --id `$a[0] -e --source winget --silent --accept-source-agreements --accept-package-agreements | Out-Null
    if (`$LASTEXITCODE -eq 0) { Write-Output "   Installé." }
    else {
        winget list --id `$a[0] -e --accept-source-agreements | Out-Null
        if (`$LASTEXITCODE -eq 0) { Write-Output "   Déjà installé." } else { Write-Output "   Pas installé. Utilise le lien du site officiel." }
    }
}
Write-Output "Fini."
"@
}

$pageLogiciels = {
    Titre 'Logiciels'
    Texte 'Coche les logiciels voulus, puis clique sur « Installer la sélection ». Ils sont téléchargés avec winget, l''outil de Microsoft.' 10 '#5B6B82'
    $script:cases = @()
    $categorie = ''
    foreach ($l in $logiciels) {
        if ($l[0] -ne $categorie) { $categorie = $l[0]; Texte $categorie 13 '#1D4ED8' 'Bold' }
        $rangee = New-Object Windows.Forms.FlowLayoutPanel
        $rangee.AutoSize = $true
        $rangee.WrapContents = $false
        $rangee.Margin = New-Object Windows.Forms.Padding(0)
        $case = New-Object Windows.Forms.CheckBox
        $case.Text = $l[1]
        $case.Tag = $l
        $case.Font = Police 11
        $case.Size = New-Object Drawing.Size(440, 28)
        $lienSite = New-Object Windows.Forms.LinkLabel
        $lienSite.Text = 'Site officiel'
        $lienSite.Tag = $l[3]
        $lienSite.LinkColor = Couleur '#1D4ED8'
        $lienSite.AutoSize = $true
        $lienSite.Margin = New-Object Windows.Forms.Padding(0, 6, 0, 0)
        $lienSite.Add_LinkClicked({ Ouvrir $this.Tag })
        $rangee.Controls.Add($case)
        $rangee.Controls.Add($lienSite)
        $zone.Controls.Add($rangee)
        $script:cases += $case
    }
    Bouton 'Installer la sélection' {
        $choisis = @($script:cases | Where-Object { $_.Checked } | ForEach-Object { , $_.Tag })
        if ($choisis.Count -eq 0) { Message 'Coche au moins un logiciel.' }
        elseif (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Message 'L''outil winget n''est pas installé. Installe « Programme d''installation d''application » depuis le Microsoft Store, ou utilise les liens « Site officiel ».' }
        elseif (Confirmer "Installer $($choisis.Count) logiciel(s) ? En continuant, tu acceptes leurs conditions d'utilisation. Windows peut te demander « Oui ou Non ».") {
            Executer 'Installation des logiciels' (CommandeInstallation $choisis) -encodage 'UTF8'
        }
    }
}

# ---------- Mon compte ----------
$base = 'https://reparetoi-50576-default-rtdb.firebaseio.com'
$cleWeb = 'AIzaSyDBvOIl6iKlwwSz3bHej1-3K4vKfIOE1Lw'   # clé publique du site, la même que sur le Web
$script:session = $null
$script:rester = $true    # « Rester connecté sur cet ordinateur »
# Le mot de passe n'est jamais enregistré. Seul un jeton de connexion est gardé, chiffré par Windows pour l'utilisateur de cette session.
$fichierSession = Join-Path (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'RepareToi') 'session.dat'

function GarderSession($jetonDurable) {
    try {
        [void](New-Item -ItemType Directory -Path (Split-Path $fichierSession) -Force)
        ConvertTo-SecureString $jetonDurable -AsPlainText -Force | ConvertFrom-SecureString | Set-Content -LiteralPath $fichierSession
    } catch { }
}
function LireSessionGardee {
    if (-not (Test-Path -LiteralPath $fichierSession)) { return '' }
    try {
        $secret = (Get-Content -LiteralPath $fichierSession -Raw).Trim() | ConvertTo-SecureString
        (New-Object Net.NetworkCredential('', $secret)).Password
    } catch { '' }
}
function OublierSession { Remove-Item -LiteralPath $fichierSession -Force -ErrorAction SilentlyContinue }

function Deconnecter { $script:session = $null; OublierSession }

# Vrai si on est connecté ; renouvelle la connexion au besoin avec le jeton gardé.
function SessionValide {
    if ($script:session -and (Get-Date) -le $script:session.fin) { return $true }
    $durable = if ($script:session) { $script:session.durable } else { LireSessionGardee }
    $garde = Test-Path -LiteralPath $fichierSession
    $script:session = $null
    if (-not $durable) { return $false }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $r = Invoke-RestMethod -Method Post -Uri "https://securetoken.googleapis.com/v1/token?key=$cleWeb" -Body "grant_type=refresh_token&refresh_token=$([uri]::EscapeDataString($durable))" -ContentType 'application/x-www-form-urlencoded' -TimeoutSec 15
        $moi = (ServiceCompte 'lookup' @{ idToken = $r.id_token }).users[0]
        $script:session = @{ uid = $r.user_id; jeton = $r.id_token; durable = $r.refresh_token; courriel = $moi.email; fin = (Get-Date).AddMinutes(55); verifie = [bool]$moi.emailVerified }
        if ($garde) { GarderSession $r.refresh_token }
        return $true
    } catch {
        # Jeton refusé (mot de passe changé, compte désactivé) : on l'efface. Sans Internet, on le garde.
        if ("$($_.ErrorDetails.Message)" -match 'TOKEN_EXPIRED|INVALID_REFRESH_TOKEN|USER_DISABLED|USER_NOT_FOUND') { OublierSession }
        return $false
    }
}


# Appel au service de connexion (le même que le site).
function ServiceCompte($action, $corps) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $octets = [Text.Encoding]::UTF8.GetBytes(($corps | ConvertTo-Json))
    Invoke-RestMethod -Method Post -Uri "https://identitytoolkit.googleapis.com/v1/accounts:$($action)?key=$cleWeb" -Headers @{ 'X-Firebase-Locale' = 'fr' } -Body $octets -ContentType 'application/json; charset=utf-8' -TimeoutSec 20
}

function ErreurCompte($d) {
    if ($d -match 'EMAIL_EXISTS') { return 'Ce courriel a déjà un compte. Choisis « J''ai déjà un compte ».' }
    if ($d -match 'WEAK_PASSWORD|PASSWORD_DOES_NOT_MEET') { return 'Choisis un mot de passe plus long (au moins 6 caractères).' }
    if ($d -match 'INVALID_LOGIN_CREDENTIALS|INVALID_PASSWORD|EMAIL_NOT_FOUND') { return 'Courriel ou mot de passe incorrect.' }
    if ($d -match 'INVALID_EMAIL') { return 'Ce courriel n''est pas valide.' }
    if ($d -match 'TOO_MANY_ATTEMPTS') { return 'Trop d''essais. Réessaie dans quelques minutes.' }
    if ($d -match 'USER_DISABLED') { return 'Ce compte est désactivé.' }
    'Ça n''a pas fonctionné. Vérifie ta connexion Internet.'
}

function CourrielVerifie {
    try { [bool](ServiceCompte 'lookup' @{ idToken = $script:session.jeton }).users[0].emailVerified } catch { $false }
}

function EnvoyerVerification {
    try { ServiceCompte 'sendOobCode' @{ requestType = 'VERIFY_EMAIL'; idToken = $script:session.jeton } | Out-Null; $true } catch { $false }
}

# Crée la fiche du compte si elle n'existe pas, comme le fait le site.
function AssurerProfil($nom) {
    $adresse = "$base/users/$($script:session.uid).json?auth=$($script:session.jeton)"
    $profil = Invoke-RestMethod -Uri $adresse -TimeoutSec 20
    if (-not $profil) {
        $octets = [Text.Encoding]::UTF8.GetBytes((@{ nom = "$nom"; email = $script:session.courriel; role = 'client'; actif = $true } | ConvertTo-Json))
        Invoke-RestMethod -Method Put -Uri $adresse -Body $octets -ContentType 'application/json; charset=utf-8' -TimeoutSec 20 | Out-Null
    }
}

function OuvrirSession($r) {
    $script:session = @{ uid = $r.localId; jeton = $r.idToken; durable = $r.refreshToken; courriel = $r.email; fin = (Get-Date).AddMinutes(55); verifie = $false }
    if ($script:rester) { GarderSession $r.refreshToken } else { OublierSession }
}

function Connecter($courriel, $motDePasse) {
    try { OuvrirSession (ServiceCompte 'signInWithPassword' @{ email = $courriel; password = $motDePasse; returnSecureToken = $true }) }
    catch { return (ErreurCompte "$($_.ErrorDetails.Message)") }
    try { AssurerProfil '' } catch { }
    $script:session.verifie = CourrielVerifie
    ''
}

function CreerCompte($nom, $courriel, $motDePasse) {
    try { OuvrirSession (ServiceCompte 'signUp' @{ email = $courriel; password = $motDePasse; returnSecureToken = $true }) }
    catch { return (ErreurCompte "$($_.ErrorDetails.Message)") }
    try { AssurerProfil $nom } catch { Message 'Le compte est créé, mais le profil n''a pas été enregistré. Reconnecte-toi plus tard.' }
    if (EnvoyerVerification) { Message "Compte créé. Un courriel de vérification a été envoyé à $($script:session.courriel). Vérifie aussi les indésirables." }
    else { Message 'Compte créé, mais le courriel de vérification n''est pas parti. Utilise « Renvoyer le courriel ».' }
    ''
}

# Les mêmes renseignements que l'outil « C'est quoi mon ordi ? ».
function InfosOrdi {
    $s = Get-CimInstance Win32_ComputerSystem
    $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
    $pct = [int][math]::Floor(100 * $c.FreeSpace / $c.Size)
    $infos = [ordered]@{
        ordinateur = "$($s.Manufacturer) $($s.Model)"
        windows    = (Get-CimInstance Win32_OperatingSystem).Caption
        processeur = (Get-CimInstance Win32_Processor).Name -join ', '
        memoire    = "$(Go $s.TotalPhysicalMemory) Go"
        graphique  = (Get-CimInstance Win32_VideoController).Name -join ', '
        disques    = (Get-PhysicalDisk | ForEach-Object { "$($_.FriendlyName) - $($_.MediaType) - $(Go $_.Size) Go" }) -join "`n"
        lecteur    = "$(Go $c.FreeSpace) Go libres sur $(Go $c.Size) Go ($pct %)"
        statut     = if ($pct -gt 10) { "C: OK - il reste plus de 10 % d'espace" } else { "C: ATTENTION - il reste 10 % d'espace ou moins" }
    }
    foreach ($k in @($infos.Keys)) {
        $v = "$($infos[$k])"
        if ($v.Length -gt 500) { $infos[$k] = $v.Substring(0, 500) }
    }
    $infos
}

# Toujours le même identifiant pour le même ordinateur : un nouvel envoi remplace l'ancien.
function IdOrdi($texte) {
    $h = [Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($texte))
    'W' + (($h[0..5] | ForEach-Object { $_.ToString('x2') }) -join '')
}

function EnvoyerOrdi($infos) {
    $donnees = @{ date = @{ '.sv' = 'timestamp' } }
    foreach ($k in $infos.Keys) { $donnees[$k] = $infos[$k] }
    $id = IdOrdi (Get-CimInstance Win32_ComputerSystemProduct).UUID
    $octets = [Text.Encoding]::UTF8.GetBytes(($donnees | ConvertTo-Json))
    Invoke-RestMethod -Method Put -Uri "$base/dossier/$($script:session.uid)/ordis/$id.json?auth=$($script:session.jeton)" -Body $octets -ContentType 'application/json; charset=utf-8' -TimeoutSec 20 | Out-Null
}

function Champ($libelle, [switch]$Secret) {
    Texte $libelle 10 '#5B6B82'
    $t = New-Object Windows.Forms.TextBox
    $t.Width = 420
    $t.Font = Police 12
    $t.UseSystemPasswordChar = [bool]$Secret
    $t.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 12)
    $zone.Controls.Add($t)
    $t
}

function CaseRester {
    $c = New-Object Windows.Forms.CheckBox
    $c.Text = 'Rester connecté (décoche sur un ordinateur partagé)'
    $c.Font = Police 10
    $c.AutoSize = $true
    $c.Checked = $script:rester
    $c.Add_CheckedChanged({ $script:rester = $this.Checked })
    $zone.Controls.Add($c)
}

$script:inscription = $false
$pageCompte = {
    Titre 'Mon compte'
    if (-not (SessionValide)) {
        Texte 'C''est le même compte que sur le site. Ton mot de passe est envoyé de façon chiffrée au service de connexion (Google Firebase) et n''est pas enregistré sur l''ordinateur.' 10 '#5B6B82'
        if ($script:inscription) {
            Texte 'Créer un compte' 14 '#1D4ED8' 'Bold'
            $script:champNom = Champ 'Nom'
            $script:champCourriel = Champ 'Courriel'
            $script:champPasse = Champ 'Mot de passe (au moins 6 caractères)' -Secret
            $script:champPasse2 = Champ 'Répète le mot de passe' -Secret
            $script:accord = New-Object Windows.Forms.CheckBox
            $script:accord.Text = 'J''accepte la politique de confidentialité.'
            $script:accord.Font = Police 10
            $script:accord.AutoSize = $true
            $zone.Controls.Add($script:accord)
            Bouton 'Lire la politique de confidentialité' { Ouvrir ($site + '#/confidentialite') }
            CaseRester
            Bouton 'Créer mon compte' {
                $nom = $script:champNom.Text.Trim()
                if (-not $nom -or -not $script:champCourriel.Text.Trim() -or -not $script:champPasse.Text) { Message 'Remplis toutes les cases.'; return }
                if ($nom.Length -gt 100) { Message 'Le nom est trop long.'; return }
                if ($script:champPasse.Text -cne $script:champPasse2.Text) { Message 'Les deux mots de passe sont différents.'; return }
                if (-not $script:accord.Checked) { Message 'Coche la case pour accepter la politique de confidentialité.'; return }
                $f.Cursor = 'WaitCursor'
                $erreur = CreerCompte $nom $script:champCourriel.Text.Trim() $script:champPasse.Text
                $f.Cursor = 'Default'
                if ($erreur) { Message $erreur } else { $script:inscription = $false; Page $pageCompte }
            }
            Bouton 'J''ai déjà un compte' { $script:inscription = $false; Page $pageCompte }
        } else {
            $script:champCourriel = Champ 'Courriel'
            $script:champPasse = Champ 'Mot de passe' -Secret
            CaseRester
            Bouton 'Me connecter' {
                if (-not $script:champCourriel.Text.Trim() -or -not $script:champPasse.Text) { Message 'Entre ton courriel et ton mot de passe.'; return }
                $f.Cursor = 'WaitCursor'
                $erreur = Connecter $script:champCourriel.Text.Trim() $script:champPasse.Text
                $f.Cursor = 'Default'
                $script:champPasse.Text = ''
                if ($erreur) { Message $erreur } else { Page $pageCompte }
            }
            Bouton 'Créer un compte' { $script:inscription = $true; Page $pageCompte }
            Bouton 'Mot de passe oublié' {
                $c = $script:champCourriel.Text.Trim()
                if (-not $c) { Message 'Écris d''abord ton courriel dans la case.'; return }
                try { ServiceCompte 'sendOobCode' @{ requestType = 'PASSWORD_RESET'; email = $c } | Out-Null; Message 'Si ce courriel a un compte, tu vas recevoir un lien. Vérifie aussi les indésirables.' }
                catch { Message (ErreurCompte "$($_.ErrorDetails.Message)") }
            }
        }
    } elseif (-not $script:session.verifie) {
        Texte "Connecté : $($script:session.courriel)" 12 '#1F2937' 'Bold'
        Texte 'Vérifie ton courriel : clique sur le lien que tu as reçu, puis reviens ici. Regarde aussi les indésirables.' 11 '#B45309'
        Bouton 'J''ai cliqué sur le lien' {
            $script:session.verifie = CourrielVerifie
            if ($script:session.verifie) { Page $pageCompte } else { Message 'Le courriel n''est pas encore vérifié.' }
        }
        Bouton 'Renvoyer le courriel' {
            if (EnvoyerVerification) { Message 'Courriel envoyé.' } else { Message 'Pas envoyé. Attends quelques minutes et réessaie.' }
        }
        Bouton 'Me déconnecter' { Deconnecter; Page $pageCompte }
    } else {
        Texte "Connecté : $($script:session.courriel)" 12 '#15803D' 'Bold'
        Bouton 'Voir mon profil' { Page $pageProfil }
        $script:infos = InfosOrdi
        Texte 'Voici ce qui sera ajouté à ton profil :' 11
        foreach ($k in $script:infos.Keys) { Texte "$($script:infos[$k])" 9 '#5B6B82' }
        Bouton 'Ajouter cet ordinateur à mon profil' {
            if (-not (SessionValide)) { Message 'La session est expirée. Reconnecte-toi.'; Page $pageCompte; return }
            try {
                EnvoyerOrdi $script:infos
                Message 'Ajouté à ton profil. Tu le verras sur le site, dans la section de tes ordinateurs.'
            } catch { Message 'Pas enregistré. Vérifie ta connexion Internet, puis reconnecte-toi.' }
        }
        Bouton 'Me déconnecter' { Deconnecter; Page $pageCompte }
    }
}

# ---------- Mon profil (lecture des renseignements enregistrés) ----------
function Lire($chemin) {
    Invoke-RestMethod -Uri "$base/$chemin.json?auth=$($script:session.jeton)" -TimeoutSec 20
}
# Les éléments d'une liste de la base, du plus récent au plus ancien.
function Elements($o) {
    if ($null -eq $o) { return }
    $liste = @($o.PSObject.Properties | Sort-Object Name -Descending | ForEach-Object { $_.Value })
    $liste
}
function Jour($ms) {
    if ($ms) { [DateTimeOffset]::FromUnixTimeMilliseconds([long]$ms).LocalDateTime.ToString('yyyy-MM-dd') } else { '' }
}
function Joindre2($valeurs) { @($valeurs | Where-Object { "$_" }) -join '  -  ' }

function Section($titre, $elements, $vide, $format) {
    Texte $titre 14 '#1D4ED8' 'Bold'
    $liste = @($elements | Where-Object { $_ })
    if ($liste.Count -eq 0) { Texte $vide 10 '#5B6B82'; return }
    foreach ($x in $liste) { Texte (& $format $x) 10 }
}

$pageProfil = {
    Titre 'Mon profil'
    if (-not (SessionValide)) {
        Texte 'Connecte-toi pour voir ton profil.'
        Bouton 'Me connecter' { Page $pageCompte }
        return
    }
    Bouton 'Actualiser' { Page $pageProfil }
    Bouton 'Modifier sur le site' { Ouvrir ($site + '#/connexion') }
    $uid = $script:session.uid
    try {
        $moi = Lire "users/$uid"
        $dossierClient = Lire "dossier/$uid"
        $demandes = Lire "demandes/$uid"
        $questions = Lire "questions/$uid"
        $contenu = Lire 'contenu/serviceTech'
        $credits = if ($contenu -eq $true) { Lire "credits/$uid" }
    } catch { Texte 'Impossible de lire ton profil. Vérifie ta connexion Internet, puis reconnecte-toi.' 11 '#B45309'; return }

    Texte 'Mes informations' 14 '#1D4ED8' 'Bold'
    Texte "Nom : $($moi.nom)`nCourriel : $($script:session.courriel)`nTéléphone : $($moi.telephone)"

    if ($contenu -eq $true) {
        $solde = if ($credits.solde) { $credits.solde } else { 0 }
        Section "Mes crédits : $solde" (Elements $credits.historique | Select-Object -First 10) 'Aucun mouvement.' { param($x) Joindre2 $x.date, $x.motif, $x.montant }
    }
    Section 'Mes ordinateurs' (Elements $dossierClient.ordis | Sort-Object { [long]$_.date } -Descending) 'Aucun ordinateur enregistré.' {
        param($x) "$($x.ordinateur)  ($(Jour $x.date))`n$($x.statut)`nWindows : $($x.windows)`nProcesseur : $($x.processeur)`nMémoire : $($x.memoire)`nCarte graphique : $($x.graphique)`nDisques : $($x.disques)`nLecteur C : $($x.lecteur)"
    }
    Section 'Mes appareils' (Elements $dossierClient.appareils) 'Aucun appareil.' {
        param($x)
        $lignes = @((Joindre2 $x.nom, $x.modele))
        if ($x.achat) { $lignes += "Achat : $($x.achat)" }
        if ($x.garantie) { $lignes += "Fin de garantie : $($x.garantie)" }
        if ($x.notes) { $lignes += "$($x.notes)" }
        $lignes -join "`n"
    }
    Section 'Mes tests de vitesse (5 derniers)' (Elements $dossierClient.vitesse | Select-Object -First 5) 'Aucun test enregistré.' {
        param($x) "$(Jour $x.date)  -  réception $($x.reception) Mbit/s, envoi $($x.envoi) Mbit/s, délai $($x.delai) ms`n$(Joindre2 $x.test, $x.appareil, $x.fournisseur)"
    }
    Section 'Mes demandes' (Elements $demandes) 'Aucune demande.' { param($x) "$(Joindre2 $x.date, $x.service, $x.statut)`n$($x.description)" }
    Section 'Mes questions' (Elements $questions) 'Aucune question.' {
        param($x)
        $t = "$(Joindre2 $x.date, $x.statut)`n$($x.titre)"
        if ($x.reponse) { $t += "`nRéponse : $($x.reponse)" }
        $t
    }
    Section 'Mes rendez-vous' (Elements $dossierClient.rdv) 'Aucun rendez-vous.' { param($x) Joindre2 $x.jour, $x.plage, $x.type, $x.sujet, $x.statut }
    $documents = Elements $dossierClient.documents | Where-Object { $contenu -eq $true -or $_.type -ne 'Facture' }
    Section 'Mes documents' $documents 'Aucun document.' { param($x) Joindre2 $x.type, $x.titre, $x.montant, $x.statut }
}

# ---------- Solutions ----------
# Fiches fournies avec le programme. Une catégorie modifiée sur le site remplace sa copie d'ici.
$fichesBase = @'
{
 "Internet / Wi-Fi": [
  {
   "titre": "Plus d’Internet : pilote réseau",
   "texte": "1. Branche le cellulaire à l’ordinateur avec un câble USB.\n2. Sur Android, active le partage de connexion USB. Sous Windows, l’ordinateur peut alors avoir Internet même sans son pilote Wi-Fi.\n3. Lance Windows Update et regarde les mises à jour facultatives de pilotes.\nAttention aux données mobiles utilisées.",
   "lien": ""
  },
  {
   "titre": "Télécharger le pilote : Dell",
   "texte": "1. Sur le cellulaire, cherche le modèle exact de l’ordinateur et télécharge le pilote réseau pour ta version de Windows.\n2. Branche le téléphone, choisis Transfert de fichiers.\n3. Copie le fichier du dossier Téléchargements vers l’ordinateur, puis lance-le.",
   "lien": "https://www.dell.com/support"
  },
  {
   "titre": "Télécharger le pilote : HP",
   "texte": "Trouve le modèle exact, télécharge le pilote réseau, puis copie-le par USB (Transfert de fichiers).",
   "lien": "https://support.hp.com"
  },
  {
   "titre": "Télécharger le pilote : Lenovo",
   "texte": "Trouve le modèle exact, télécharge le pilote réseau, puis copie-le par USB (Transfert de fichiers).",
   "lien": "https://pcsupport.lenovo.com"
  },
  {
   "titre": "Redémarrer l’équipement",
   "texte": "Débranche le modem et le routeur 30 secondes. Rebranche le modem, puis le routeur, et attends 3 minutes.",
   "lien": ""
  },
  {
   "titre": "Comparer avec un autre appareil",
   "texte": "Si aucun appareil ne se connecte, vérifie auprès de ton fournisseur s’il y a une panne.",
   "lien": ""
  }
 ],
 "Imprimante": [
  {
   "titre": "Vérifier l’imprimante",
   "texte": "Regarde le papier, l’encre et les messages à l’écran, puis redémarre-la.",
   "lien": ""
  },
  {
   "titre": "Vider la file d’attente",
   "texte": "Annule les documents bloqués et vérifie que la bonne imprimante est choisie.",
   "lien": ""
  }
 ],
 "Ordinateur lent": [
  {
   "titre": "Vérifier le disque : HDD ou SSD ?",
   "texte": "1. Ouvre le Gestionnaire des tâches (Ctrl + Maj + Échap).\n2. Va dans Performance, puis clique sur Disque.\n3. Regarde le type : HDD (disque mécanique) ou SSD.\nSi c’est un HDD, on recommande de le remplacer par un SSD. Sauvegarde tes fichiers avant. Bruits de clic ou erreurs : sauvegarde l’essentiel tout de suite et appelle un technicien.",
   "lien": ""
  },
  {
   "titre": "Redémarrer et faire de la place",
   "texte": "Redémarre, ferme les programmes inutiles et garde 10 à 15 % du disque libre.",
   "lien": ""
  },
  {
   "titre": "Mettre à jour",
   "texte": "Installe les mises à jour du système, puis redémarre.",
   "lien": ""
  }
 ],
 "Virus / piratage": [
  {
   "titre": "Première analyse avec AdwCleaner (Windows)",
   "texte": "Gratuit, de Malwarebytes. Télécharge-le seulement du site officiel, lance l’analyse et vérifie les résultats avant de nettoyer. Il vise les publiciels et programmes indésirables, pas tous les virus.",
   "lien": "https://www.malwarebytes.com/adwcleaner/"
  },
  {
   "titre": "Analyse complète avec Sécurité Windows",
   "texte": "Ouvre Sécurité Windows, Protection contre les virus, Options d’analyse, puis lance une analyse complète.",
   "lien": ""
  },
  {
   "titre": "Argent ou mots de passe à risque ?",
   "texte": "Déconnecte l’appareil d’Internet. Depuis un autre appareil, change tes mots de passe et avise ta banque. Demande un technicien.",
   "lien": ""
  }
 ],
 "Installation": [
  {
   "titre": "Imprimante réseau avec câble (filaire)",
   "texte": "1. Installe l’encre et le papier, puis allume l’imprimante.\n2. Branche un câble réseau entre l’imprimante et ton routeur.\n3. Imprime la page de configuration réseau depuis le menu de l’imprimante et note son adresse IP.\n4. Sur l’ordinateur, branché au même réseau : Paramètres, Bluetooth et appareils, Imprimantes et scanners, Ajouter un appareil.\n5. Si elle n’apparaît pas, choisis Ajouter manuellement, l’ajout par adresse IP, puis entre l’adresse notée.\n6. Imprime une page de test.",
   "lien": ""
  },
  {
   "titre": "Imprimante réseau en Wi-Fi",
   "texte": "1. Allume l’imprimante et ouvre son menu Réseau ou Sans fil.\n2. Choisis l’assistant Wi-Fi, ton réseau, puis entre le mot de passe sur l’imprimante.\n3. Sans écran, suis l’application ou le guide du fabricant.\n4. Sur l’ordinateur, connecté au même réseau : Paramètres, Bluetooth et appareils, Imprimantes et scanners, Ajouter un appareil.\n5. Imprime une page de test.\nLe réseau invité empêche souvent l’ordinateur de voir l’imprimante.",
   "lien": ""
  },
  {
   "titre": "Vérifier les pilotes : pourquoi c’est important",
   "texte": "Un pilote permet à Windows de communiquer avec un appareil (Wi-Fi, son, écran, imprimante).\n\nPourquoi c’est important : sans le bon pilote, un appareil peut ne pas fonctionner, perdre des fonctions (comme la numérisation), causer des plantages ou laisser une faille de sécurité.\n\nVérifier :\n1. Clic droit sur Démarrer, puis Gestionnaire de périphériques.\n2. Cherche un triangle jaune ou un « Périphérique inconnu ».\n3. Aucun signe ne garantit pas que les pilotes sont à jour : ouvre aussi Windows Update et les mises à jour facultatives.\n4. S’il manque un pilote, prends-le sur le site du fabricant de l’ordinateur ou de l’appareil.\n\nÉvite les programmes qui promettent de mettre à jour tous les pilotes.",
   "lien": ""
  },
  {
   "titre": "Se préparer",
   "texte": "Rassemble les câbles, les mots de passe et le guide du fabricant.",
   "lien": ""
  }
 ],
 "Formation": [
  {
   "titre": "Préciser ton besoin",
   "texte": "Note le logiciel ou l’appareil et ce que tu veux être capable de faire.",
   "lien": ""
  }
 ],
 "Trucs et astuces": [
  {
   "titre": "Créer un bon mot de passe",
   "texte": "• Utilise une phrase de passe : au moins 4 mots sans lien entre eux, 15 caractères ou plus.\n• Un mot de passe différent pour chaque compte.\n• Évite les noms, les dates de naissance et les suites comme 1234.\n• Garde-les dans un gestionnaire (ex. Bitwarden, 1Password).\n• Active la vérification en deux étapes, surtout pour le courriel et la banque.",
   "lien": ""
  },
  {
   "titre": "Antivirus gratuit",
   "texte": "• Microsoft Defender : inclus dans Windows, suffisant pour la plupart des gens prudents.\n• Avast ou AVG gratuit : bons résultats en laboratoire en 2026, mais avec des offres payantes affichées.\nInstalle un seul antivirus en temps réel.",
   "lien": ""
  },
  {
   "titre": "Antivirus payant",
   "texte": "• Bitdefender Total Security ou Norton 360.\n• Utile pour protéger plusieurs appareils ou avoir des extras (contrôle parental, VPN, sauvegarde).\n• Vérifie le prix au renouvellement, souvent plus élevé que la première année.",
   "lien": ""
  },
  {
   "titre": "Choisir son forfait Internet",
   "texte": "Vitesse de départ suggérée :\n• 1 ou 2 personnes, usage léger : environ 50 Mb/s.\n• Famille, vidéo et télétravail : 100 à 300 Mb/s.\n• Gros téléchargements, nombreux appareils : 500 Mb/s ou plus.\nCompare aussi la vitesse d’envoi, la limite de données, les frais d’équipement, la durée du contrat et le prix après la promotion.",
   "lien": ""
  },
  {
   "titre": "Sauvegarder ses fichiers",
   "texte": "Règle 3-2-1 : 3 copies, sur 2 supports différents, dont 1 hors de la maison (ex. nuage).",
   "lien": ""
  },
  {
   "titre": "Reconnaître une arnaque",
   "texte": "Méfie-toi de l’urgence, des liens inattendus et des faux « techniciens » qui appellent. Ne donne jamais un code de vérification.",
   "lien": ""
  }
 ],
 "Top 10 Windows": [
  {
   "titre": "1. Pourquoi mon ordinateur est-il lent ?",
   "texte": "Redémarre. Ouvre le Gestionnaire des tâches (Ctrl + Maj + Échap) pour voir ce qui consomme. Dans Performance, Disque, vérifie le type : un HDD devrait être remplacé par un SSD. Désactive les applications inutiles au démarrage.",
   "lien": ""
  },
  {
   "titre": "2. Pourquoi la mise à jour Windows échoue-t-elle ?",
   "texte": "Libère de l’espace, redémarre et réessaie. Lance ensuite l’utilitaire de résolution des problèmes de Windows Update.",
   "lien": ""
  },
  {
   "titre": "3. Que faire avec un écran bleu ?",
   "texte": "Note le code d’arrêt. Débranche les appareils récemment ajoutés et installe les mises à jour. Si ça revient, sauvegarde tes fichiers et appelle un technicien.",
   "lien": ""
  },
  {
   "titre": "4. Pourquoi Windows ne démarre-t-il pas ?",
   "texte": "Débranche les clés USB. Essaie la réparation du démarrage dans l’environnement de récupération. Une clé de récupération BitLocker peut être demandée. Ne réinitialise pas sans sauvegarde.",
   "lien": ""
  },
  {
   "titre": "5. Pourquoi le Wi-Fi ne fonctionne-t-il pas ?",
   "texte": "Désactive le mode avion, redémarre le modem et l’ordinateur, puis oublie le réseau et reconnecte-toi.",
   "lien": ""
  },
  {
   "titre": "6. Pourquoi n’ai-je plus de son ?",
   "texte": "Vérifie le volume et la sortie audio dans Paramètres, Système, Son. Redémarre et mets à jour le pilote audio.",
   "lien": ""
  },
  {
   "titre": "7. Pourquoi mon imprimante n’imprime-t-elle pas ?",
   "texte": "Vérifie le câble ou le Wi-Fi, vide la file d’attente et redémarre l’imprimante et l’ordinateur.",
   "lien": ""
  },
  {
   "titre": "8. Comment libérer de l’espace ?",
   "texte": "Paramètres, Système, Stockage. Vérifie les fichiers temporaires avant de les supprimer et désinstalle les programmes inutiles.",
   "lien": ""
  },
  {
   "titre": "9. Comment réparer des fichiers Windows endommagés ?",
   "texte": "Ouvre Terminal en administrateur. Lance DISM /Online /Cleanup-Image /RestoreHealth, puis sfc /scannow. Redémarre.",
   "lien": ""
  },
  {
   "titre": "10. J’ai Windows 10 : que faire ?",
   "texte": "La prise en charge habituelle est terminée depuis le 14 octobre 2025. Passe à Windows 11 si ton PC est compatible. Sinon, inscris-le aux mises à jour de sécurité prolongées (ESU), offertes jusqu’au 12 octobre 2027 aux appareils admissibles.",
   "lien": ""
  }
 ]
}
'@ | ConvertFrom-Json
$fichierVues = Join-Path (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'RepareToi') 'solutions-vues.txt'
$script:signalees = @{}
$script:fichesSite = $null
$script:categorie = ''

# Les solutions publiées sur le site, la plus récente en premier. $null sans Internet.
function SolutionsPubliees {
    try { $o = Invoke-RestMethod -Uri "$base/solutionsPubliques.json" -TimeoutSec 8 } catch { return $null }
    $liste = @()
    if ($o) { $liste = @($o.PSObject.Properties | ForEach-Object { [pscustomobject]@{ cle = $_.Name; titre = "$($_.Value.titre)"; solution = "$($_.Value.solution)"; date = "$($_.Value.date)" } } | Sort-Object date, cle -Descending) }
    , $liste
}
function VuesConnues { if (Test-Path -LiteralPath $fichierVues) { @(Get-Content -LiteralPath $fichierVues) } else { $null } }
function NoterVues($cles) {
    try {
        [void](New-Item -ItemType Directory -Path (Split-Path $fichierVues) -Force)
        Set-Content -LiteralPath $fichierVues -Value (@('-') + @($cles))   # « - » : le fichier n'est jamais vide
    } catch { }
}

# Combien de solutions pas encore vues ni annoncées. La toute première fois, rien n'est « nouveau ».
function SolutionsInedites {
    $liste = SolutionsPubliees
    if ($null -eq $liste) { return 0 }
    $vues = VuesConnues
    if ($null -eq $vues) { NoterVues @($liste | ForEach-Object { $_.cle }); return 0 }
    $n = @($liste | Where-Object { $vues -notcontains $_.cle -and -not $script:signalees[$_.cle] })
    foreach ($x in $n) { $script:signalees[$x.cle] = $true }
    $n.Count
}

function FichesDe($categorie) {
    $cle = $categorie -replace '[.#$\[\]/]', '_'
    $modifiee = if ($script:fichesSite) { $script:fichesSite.$cle } else { $null }
    if ($modifiee) { @($modifiee.liste | Where-Object { $_ -and -not $_.masque }) }
    else { @($fichesBase.$categorie) }
}

# ---------- « Ça n'a pas réglé mon problème » ----------
# La question part sur le site (comme « Demander une solution »), avec le titre de la fiche.
function EnvoyerPasRegle($titreFiche, $details) {
    $titre = "Pas réglé : $titreFiche"
    if ($titre.Length -gt 150) { $titre = $titre.Substring(0, 150) }
    $details = "$details".Trim()
    if ($details.Length -gt 1500) { $details = $details.Substring(0, 1500) }
    $corps = @{ titre = $titre; details = $details; date = (Get-Date -Format 'yyyy-MM-dd'); statut = 'En attente' } | ConvertTo-Json
    [void](Invoke-RestMethod -Method Post -Uri "$base/questions/$($script:session.uid).json?auth=$($script:session.jeton)" -Body ([Text.Encoding]::UTF8.GetBytes($corps)) -ContentType 'application/json; charset=utf-8' -TimeoutSec 20)
    # Avis à l'équipe par courriel. La question est déjà enregistrée même si ceci échoue.
    try { [void](Invoke-WebRequest -Method Post -Uri ($site + '__forms.html') -Body @{ 'form-name' = 'rapport'; ticket = 'Nouvelle question'; technicien = ''; client = ''; rapport = "$titre`n`n$details" } -UseBasicParsing -TimeoutSec 20) } catch { NoterErreur 'Avis par courriel' $_ }
}

function PasRegle($titreFiche) {
    if (-not (SessionValide)) {
        Message 'Pour envoyer ta question et recevoir la réponse, connecte-toi à ton compte (ou crée-le, c''est gratuit).'
        Page $pageCompte
        return
    }
    $d = New-Object Windows.Forms.Form
    $d.Text = 'RépareToi'
    $d.ClientSize = New-Object Drawing.Size(520, 300)
    $d.StartPosition = 'CenterParent'
    $d.FormBorderStyle = 'FixedDialog'
    $d.MaximizeBox = $false
    $d.MinimizeBox = $false
    $d.BackColor = Couleur '#F4F6FA'
    $intro = New-Object Windows.Forms.Label
    $intro.UseMnemonic = $false
    $intro.Text = "$titreFiche`nQu'as-tu essayé, et qu'est-ce qui se passe encore ? N'écris aucun mot de passe."
    $intro.Font = Police 10
    $intro.SetBounds(16, 14, 488, 68)
    $champ = New-Object Windows.Forms.TextBox
    $champ.Multiline = $true
    $champ.ScrollBars = 'Vertical'
    $champ.MaxLength = 1500
    $champ.Font = Police 10
    $champ.SetBounds(16, 88, 488, 140)
    $ok = New-Object Windows.Forms.Button
    $ok.Text = 'Envoyer'
    $ok.DialogResult = 'OK'
    $ok.SetBounds(284, 246, 105, 36)
    $non = New-Object Windows.Forms.Button
    $non.Text = 'Annuler'
    $non.DialogResult = 'Cancel'
    $non.SetBounds(399, 246, 105, 36)
    $d.Controls.AddRange(@($intro, $champ, $ok, $non))
    $d.CancelButton = $non
    $envoyer = $d.ShowDialog($f) -eq 'OK'
    $details = $champ.Text
    $d.Dispose()
    if (-not $envoyer) { return }
    try { EnvoyerPasRegle $titreFiche $details }
    catch {
        NoterErreur 'Envoi d''une question' $_
        Message 'L''envoi a échoué. Vérifie ta connexion Internet et réessaie.'
        return
    }
    Message 'Question envoyée. La réponse apparaîtra sur le site et dans « Mon profil ».'
}

function Lien-Fiche($texte, $donnee, $action) {
    $l = New-Object Windows.Forms.LinkLabel
    $l.UseMnemonic = $false
    $l.Text = $texte
    $l.Tag = $donnee
    $l.LinkColor = Couleur '#1D4ED8'
    $l.AutoSize = $true
    $l.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 14)
    $l.Add_LinkClicked($action)
    $zone.Controls.Add($l)
}

function AfficherFiche($titre, $texte, $lien = '') {
    Texte $titre 13 '#1D4ED8' 'Bold'
    Texte $texte 11
    if ("$lien" -match '^https://') { Lien-Fiche 'Ouvrir le site' "$lien" { Ouvrir $this.Tag } }
    Lien-Fiche 'Ça n''a pas réglé mon problème' "$titre" { PasRegle $this.Tag }
}

# ---------- Recherche dans les solutions ----------
# Sans majuscules, accents ni traits d'union : « wifi » trouve « Wi-Fi ».
function Simplifier($t) {
    $d = "$t".ToLowerInvariant().Normalize([Text.NormalizationForm]::FormD)
    ($d -replace '\p{Mn}', '') -replace '-', '' -replace [string][char]0x2019, "'"
}
# Toutes les fiches qui contiennent tous les mots ; celles dont le titre correspond d'abord.
function ChercherFiches($demande, $fiches) {
    $mots = @((Simplifier $demande) -split '\s+' | Where-Object { $_ })
    if (-not $mots.Count) { return }
    $dansTitre = @(); $ailleurs = @()
    foreach ($x in $fiches) {
        $titre = Simplifier $x.titre
        $tout = "$titre $(Simplifier $x.texte)"
        if (@($mots | Where-Object { -not $tout.Contains($_) }).Count) { continue }
        if (@($mots | Where-Object { -not $titre.Contains($_) }).Count) { $ailleurs += $x } else { $dansTitre += $x }
    }
    $dansTitre + $ailleurs
}

function ChargerFichesSite {
    try { $script:fichesSite = Invoke-RestMethod -Uri "$base/contenu/solutions.json" -TimeoutSec 8 } catch { }
}
function ToutesLesFiches($publiees) {
    foreach ($x in $publiees) { if ($x) { [pscustomobject]@{ titre = $x.titre; texte = $x.solution; lien = '' } } }
    foreach ($c in $fichesBase.PSObject.Properties.Name) { FichesDe $c }
}

$script:recherche = ''
function LancerRecherche($texte) {
    if (-not "$texte".Trim()) { Message 'Écris un mot à chercher, par exemple : imprimante, wifi, lent.'; return }
    $script:recherche = "$texte".Trim()
    Page $pageRecherche
}
function ChampRecherche {
    $champ = New-Object Windows.Forms.TextBox
    $champ.Font = Police 12
    $champ.Width = 420
    $champ.MaxLength = 80
    $champ.Text = $script:recherche
    $champ.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 8)
    $champ.Add_KeyDown({
        param($emetteur, $e)
        if ($e.KeyCode -eq 'Return') { $e.SuppressKeyPress = $true; LancerRecherche $emetteur.Text }
    })
    $zone.Controls.Add($champ)
    $script:champRecherche = $champ
    Bouton 'Chercher' { LancerRecherche $script:champRecherche.Text }
}

$pageRecherche = {
    Titre 'Recherche'
    ChampRecherche
    ChargerFichesSite
    $trouvees = @(ChercherFiches $script:recherche @(ToutesLesFiches (SolutionsPubliees)))
    Texte "$($trouvees.Count) résultat(s) pour « $($script:recherche) »" 10 '#5B6B82'
    foreach ($x in $trouvees) { AfficherFiche $x.titre $x.texte $x.lien }
    if (-not $trouvees.Count) {
        Texte 'Essaie un seul mot, ou pose ta question.' 11
        Bouton 'Poser une question sur le site' { Ouvrir ($site + '#/demander-solution') }
    }
    Bouton 'Retour aux solutions' { Page $pageSolutions }
}

$pageCategorie = {
    Titre $script:categorie
    Bouton 'Retour aux solutions' { Page $pageSolutions }
    Texte 'Odeur de brûlé ou batterie gonflée : arrête, et débranche seulement si c''est sans danger.' 10 '#B45309'
    foreach ($x in (FichesDe $script:categorie)) { AfficherFiche $x.titre $x.texte $x.lien }
    Bouton 'Retour aux solutions' { Page $pageSolutions }
}

$pageSolutions = {
    Titre 'Solutions'
    $script:recherche = ''
    ChampRecherche
    Bouton 'Actualiser' { Page $pageSolutions }
    $publiees = SolutionsPubliees
    ChargerFichesSite
    Texte 'Choisis un sujet' 14 '#1D4ED8' 'Bold'
    foreach ($c in $fichesBase.PSObject.Properties.Name) {
        Bouton $c { $script:categorie = $this.Text; Page $pageCategorie }
    }
    Texte 'Solutions publiées par RépareToi' 14 '#1D4ED8' 'Bold'
    if ($null -eq $publiees) { Texte 'Sans Internet, les nouvelles solutions ne peuvent pas être affichées.' 10 '#5B6B82'; return }
    if (-not $publiees.Count) { Texte 'Aucune solution publiée pour le moment.' 10 '#5B6B82' }
    $vues = VuesConnues
    foreach ($x in $publiees) {
        $titre = if ($null -ne $vues -and $vues -notcontains $x.cle) { "NOUVEAU  -  $($x.titre)" } else { $x.titre }
        AfficherFiche $titre $x.solution
    }
    NoterVues @($publiees | ForEach-Object { $_.cle })
    Bouton 'Poser une question sur le site' { Ouvrir ($site + '#/demander-solution') }
}

# ---------- Apprendre ----------
$lecons = [ordered]@{
    'La touche Windows et le menu Démarrer' = "La touche avec le logo Windows ouvre le menu Démarrer.`n1. Appuie dessus.`n2. Écris le nom de ce que tu cherches.`n3. Appuie sur Entrée."
    'Copier, couper et coller' = "1. Sélectionne le texte ou le fichier.`n2. Ctrl + C pour copier, ou Ctrl + X pour couper.`n3. Clique à l'endroit voulu.`n4. Ctrl + V pour coller.`nUne erreur ? Ctrl + Z annule."
    'Trouver ses fichiers' = "Touche Windows + E ouvre l'Explorateur de fichiers.`nRegarde dans Téléchargements, Documents et Images.`nTu peux écrire un nom dans la case de recherche en haut à droite."
    'Prendre une capture d''écran' = "1. Touche Windows + Maj + S.`n2. Dessine un rectangle autour de la zone voulue.`n3. Fais Ctrl + V dans un courriel ou un document."
    'Se connecter au Wi-Fi' = "1. Clique sur l'icône réseau en bas à droite.`n2. Choisis ton réseau.`n3. Entre le mot de passe, souvent écrit sous le routeur."
    'Installer et désinstaller un programme' = "Installer : télécharge-le seulement du site officiel ou du Microsoft Store.`nDésinstaller : Paramètres > Applications > Applications installées."
    'Gestionnaire des tâches' = "Ctrl + Maj + Échap l'ouvre.`nSi un programme est figé, clique dessus puis sur « Fin de tâche ».`nTon travail non enregistré dans ce programme sera perdu."
    'Sauvegarder ses photos et documents' = "1. Branche un disque externe.`n2. Copie tes dossiers Documents et Images dessus.`n3. Refais-le régulièrement.`nGarde une deuxième copie ailleurs, par exemple en ligne."
    'Reconnaître une arnaque' = "Une fenêtre qui affiche un numéro à appeler est une arnaque.`nNe donne jamais l'accès à ton ordinateur à un inconnu qui t'appelle.`nDans le doute, ferme tout et demande de l'aide."
}
$pageLecon = {
    Titre $script:lecon
    Texte $lecons[$script:lecon] 13
    Bouton 'Retour aux leçons' { Page $pageApprendre }
}

$pageApprendre = {
    Titre 'Apprendre Windows (débutant)'
    foreach ($nom in $lecons.Keys) {
        Bouton $nom { $script:lecon = $this.Text; Page $pageLecon }
    }
}

Bouton 'Bilan de santé' { Page $pageBilan } $menu 196
Bouton 'Analyser' { Page $pageScan } $menu 196
Bouton 'Mises à jour' { Page $pageMaj } $menu 196
Bouton 'Pilotes' { Page $pagePilotes } $menu 196
Bouton 'Réparer et nettoyer' { Page $pageEntretien } $menu 196
Bouton 'Solutions' { Page $pageSolutions } $menu 196
Bouton 'Apprendre Windows' { Page $pageApprendre } $menu 196
Bouton 'Logiciels' { Page $pageLogiciels } $menu 196
Bouton 'Mon compte' { Page $pageCompte } $menu 196
Bouton 'Site RépareToi' { Ouvrir $site } $menu 196

$pagesMenu = @{ 'Bilan de santé' = $pageBilan; 'Analyser' = $pageScan; 'Mises à jour' = $pageMaj; 'Pilotes' = $pagePilotes; 'Réparer et nettoyer' = $pageEntretien; 'Solutions' = $pageSolutions; 'Apprendre Windows' = $pageApprendre; 'Logiciels' = $pageLogiciels; 'Mon compte' = $pageCompte }
foreach ($b in @($menu.Controls | Where-Object { $_ -is [Windows.Forms.Button] })) {
    $b.BackColor = Couleur '#0F172A'
    $b.ForeColor = Couleur '#E2E8F0'
    $b.FlatAppearance.BorderSize = 0
    $b.FlatAppearance.MouseOverBackColor = Couleur '#1E293B'
    $b.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 3)
    if ($pagesMenu[$b.Text]) { $script:boutonsMenu += [pscustomobject]@{ bouton = $b; page = $pagesMenu[$b.Text] } }
}

$numero = New-Object Windows.Forms.LinkLabel
$numero.Text = $version
$numero.Font = Police 9
$numero.LinkColor = Couleur '#94A3B8'
$numero.Add_LinkClicked({ AfficherNouveautes })
$numero.TextAlign = 'MiddleCenter'
$numero.Size = New-Object Drawing.Size(196, 30)
$menu.Controls.Add($numero)

$verifier = New-Object Windows.Forms.LinkLabel
$verifier.Text = 'Vérifier les mises à jour'
$verifier.LinkColor = Couleur '#60A5FA'
$verifier.TextAlign = 'MiddleCenter'
$verifier.Size = New-Object Drawing.Size(196, 26)
$verifier.Add_LinkClicked({ ChercherMaj })
$menu.Controls.Add($verifier)


# ---------- Près de l'horloge : RépareToi reste ouvert et avertit ----------
$dossierDonnees = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'RepareToi'
$fichierNouvelle = Join-Path $dossierDonnees 'derniere-nouvelle.txt'
$cleDemarrage = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$exeInstalle = Join-Path $dossier 'RepareToi.exe'
$script:quitter = $false
$script:sujet = ''
$script:nouvelle = ''
$script:majSignalee = 0
$script:avisCache = $false

function MontrerFenetre {
    $f.Show()
    if ($f.WindowState -eq 'Minimized') { $f.WindowState = 'Normal' }
    $f.Activate()
}

function Avertir($sujet, $titre, $texte) {
    $script:sujet = $sujet
    $script:icone.ShowBalloonTip(10000, $titre, $texte, [Windows.Forms.ToolTipIcon]::Info)
}

# La nouvelle affichée en bannière sur le site, si elle n'a pas encore été signalée.
function NouvelleInedite {
    try {
        $a = Invoke-RestMethod -Uri "$base/annonce.json" -TimeoutSec 6
        $texte = "$($a.texte)".Trim()
    } catch { return '' }
    if (-not $texte) { return '' }
    $vue = ''
    if (Test-Path -LiteralPath $fichierNouvelle) { $vue = "$(Get-Content -LiteralPath $fichierNouvelle -Raw -Encoding UTF8)".Trim() }
    if ($texte -ceq $vue) { return '' }
    try {
        [void](New-Item -ItemType Directory -Path $dossierDonnees -Force)
        Set-Content -LiteralPath $fichierNouvelle -Value $texte -Encoding UTF8
    } catch { }
    $texte
}

function AnnoncerSolutions {
    $n = SolutionsInedites
    if ($n -gt 0) { Avertir 'solution' 'RépareToi : nouvelle solution' "$n nouvelle(s) solution(s). Clique ici pour voir." }
}

function Veiller {
    EnvoyerStatistique
    ChercherMaj -Discret
    AnnoncerSolutions
    $texte = NouvelleInedite
    if ($texte) {
        $script:nouvelle = $texte
        $court = if ($texte.Length -gt 200) { $texte.Substring(0, 197) + '...' } else { $texte }
        Avertir 'nouvelle' 'RépareToi : nouvelle information' $court
    }
    if ($script:versionOfferte -gt $build -and $script:versionOfferte -ne $script:majSignalee) {
        $script:majSignalee = $script:versionOfferte
        Avertir 'maj' 'RépareToi : mise à jour disponible' 'Clique ici pour l''installer.'
    }
}

$script:icone = New-Object Windows.Forms.NotifyIcon
$script:icone.Text = 'RépareToi'
$script:icone.Icon = if ($f.Icon) { $f.Icon } else { [Drawing.SystemIcons]::Application }
$script:icone.Visible = $true
$menuTray = New-Object Windows.Forms.ContextMenuStrip
$itemOuvrir = $menuTray.Items.Add('Ouvrir RépareToi')
$itemOuvrir.Add_Click({ MontrerFenetre })
$journalTray = $menuTray.Items.Add('Journal des erreurs')
$journalTray.Add_Click({ MontrerFenetre; Page $pageJournal })
$majTray = $menuTray.Items.Add('Vérifier les mises à jour')
$majTray.Add_Click({ MontrerFenetre; ChercherMaj })
if (Test-Path -LiteralPath $exeInstalle) {
    $demarrage = New-Object Windows.Forms.ToolStripMenuItem('Démarrer avec Windows')
    $demarrage.Checked = [bool](Get-ItemProperty $cleDemarrage -Name RepareToi -ErrorAction SilentlyContinue)
    $demarrage.Add_Click({
        try {
            if ($this.Checked) { Remove-ItemProperty $cleDemarrage -Name RepareToi -ErrorAction Stop }
            else { Set-ItemProperty $cleDemarrage -Name RepareToi -Value "`"$exeInstalle`" /tray" -ErrorAction Stop }
            $this.Checked = -not $this.Checked
        } catch { Message 'Impossible de changer ce réglage.' }
    })
    [void]$menuTray.Items.Add($demarrage)
}
$itemQuitter = $menuTray.Items.Add('Quitter')
$itemQuitter.Add_Click({ $script:quitter = $true; $f.Close() })
$script:icone.ContextMenuStrip = $menuTray
$script:icone.Add_DoubleClick({ MontrerFenetre })
$script:icone.Add_BalloonTipClicked({
    MontrerFenetre
    if ($script:sujet -eq 'maj') { ChercherMaj }
    elseif ($script:sujet -eq 'nouvelle') { Message $script:nouvelle }
    elseif ($script:sujet -eq 'solution') { Page $pageSolutions }
})

# Le X ne ferme pas : la fenêtre va près de l'horloge.
$f.Add_FormClosing({
    param($emetteur, $e)
    if (-not $script:quitter -and "$($e.CloseReason)" -eq 'UserClosing') {
        $e.Cancel = $true
        $f.Hide()
        if (-not $script:avisCache) {
            $script:avisCache = $true
            Avertir '' 'RépareToi reste ouvert' 'Il est près de l''horloge. Clic droit sur l''icône puis « Quitter » pour le fermer.'
        }
    }
})

# Nouvelle vérification toutes les 30 minutes, même quand la fenêtre est cachée.
$veille = New-Object Windows.Forms.Timer
$veille.Interval = 30 * 60 * 1000
$veille.Add_Tick({ Veiller })
$veille.Start()

$ecoute = New-Object Windows.Forms.Timer
$ecoute.Interval = 1000
$ecoute.Add_Tick({ if ($script:reveil -and $script:reveil.WaitOne(0)) { MontrerFenetre } })
$ecoute.Start()

if ($Tray) { $f.Opacity = 0 }

# Force l'affichage : un lancement discret peut sinon garder la fenêtre cachée.
$f.Add_Shown({
    if ($Tray) {
        $f.Hide()
        $f.Opacity = 1
        Veiller
        return
    }
    try {
        Add-Type -Namespace RT -Name Fenetre -MemberDefinition '[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);'
        [void][RT.Fenetre]::ShowWindow($f.Handle, 5)
        [void][RT.Fenetre]::SetForegroundWindow($f.Handle)
    } catch { }
    ChercherMaj -Silencieux
    DemanderStatistique
    EnvoyerStatistique
    AnnoncerSolutions
    $texte = NouvelleInedite
    if ($texte) { $script:nouvelle = $texte; Avertir 'nouvelle' 'RépareToi : nouvelle information' $texte }
})

foreach ($c in $menu.Controls) { if ($c -is [Windows.Forms.Button]) { $c.Height = 36 } }

# ---------- Arrière et avant (souris ou clavier) ----------
try {
    Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @'
using System;
using System.Windows.Forms;
public class FiltreNavigation : IMessageFilter {
    public Action<int> Naviguer;
    public bool PreFilterMessage(ref Message m) {
        long w = m.WParam.ToInt64();
        int sens = 0;
        if (m.Msg == 0x020C) {                      // bouton de côté de la souris relâché
            long bouton = (w >> 16) & 0xFFFF;
            if (bouton == 1) sens = -1; else if (bouton == 2) sens = 1;
        } else if (m.Msg == 0x0100) {               // touches « précédent » et « suivant »
            if (w == 0xA6) sens = -1; else if (w == 0xA7) sens = 1;
        } else if (m.Msg == 0x0104) {               // Alt + flèche
            if (w == 0x25) sens = -1; else if (w == 0x27) sens = 1;
        }
        if (sens == 0 || Naviguer == null) return false;
        Naviguer(sens);
        return true;
    }
}
'@
    $filtre = New-Object FiltreNavigation
    $filtre.Naviguer = [Action[int]] {
        param($sens)
        # Seulement quand la fenêtre principale est devant (pas pendant une tâche).
        if ([Windows.Forms.Form]::ActiveForm -ne $f) { return }
        try { Naviguer $sens } catch { NoterErreur 'Navigation' $_ }
    }
    [Windows.Forms.Application]::AddMessageFilter($filtre)
} catch { NoterErreur 'Boutons de la souris' $_ }

Page $pageBilan
[Windows.Forms.Application]::Run($f)
$script:icone.Visible = $false
$script:icone.Dispose()
