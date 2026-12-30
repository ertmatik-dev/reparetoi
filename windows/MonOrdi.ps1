# -Connecte : ouvert depuis RépareToi avec un compte déjà connecté.
param([switch]$Connecte)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

function Couleur($h) { [Drawing.ColorTranslator]::FromHtml($h) }
function Police($taille, $style = 'Regular') { New-Object Drawing.Font('Segoe UI', $taille, [Drawing.FontStyle]$style) }
function Go($o) { [math]::Round($o / 1GB) }

$cartes = [ordered]@{}
$statut = 'Disque C: impossible à lire'
$couleurStatut = '#B45309'
$pct = 0
try {
    $s = Get-CimInstance Win32_ComputerSystem
    $cartes['Ordinateur'] = "$($s.Manufacturer) $($s.Model)"
    $cartes['Windows'] = (Get-CimInstance Win32_OperatingSystem).Caption
    $cartes['Processeur'] = (Get-CimInstance Win32_Processor).Name -join ', '
    $cartes['Mémoire'] = "$(Go $s.TotalPhysicalMemory) Go"
    $cartes['Carte graphique'] = (Get-CimInstance Win32_VideoController).Name -join ', '
    $cartes['Disques'] = (Get-PhysicalDisk | ForEach-Object { "$($_.FriendlyName) - $($_.MediaType) - $(Go $_.Size) Go" }) -join "`r`n"

    $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
    $libre = 100 * $c.FreeSpace / $c.Size
    $pct = [int][math]::Floor($libre)
    $cartes['Lecteur C:'] = "$(Go $c.FreeSpace) Go libres sur $(Go $c.Size) Go ($pct %)"
    if ($libre -gt 10) {
        $statut = "C: OK - il reste plus de 10 % d'espace"
        $couleurStatut = '#15803D'
    } else {
        $statut = "C: ATTENTION - il reste 10 % d'espace ou moins"
        $couleurStatut = '#B91C1C'
    }
} catch {
    $cartes['Erreur'] = $_.Exception.Message
}
$texte = (($cartes.GetEnumerator() | ForEach-Object { "$($_.Key) : $($_.Value)" }) + $statut) -join "`r`n"

$f = New-Object Windows.Forms.Form
$f.Text = 'RépareToi'
$f.ClientSize = New-Object Drawing.Size(660, 660)
$f.StartPosition = 'CenterScreen'
$f.BackColor = Couleur '#F4F6FA'
$f.ForeColor = Couleur '#1F2937'

$zone = New-Object Windows.Forms.FlowLayoutPanel
$zone.Dock = 'Fill'
$zone.FlowDirection = 'TopDown'
$zone.WrapContents = $false
$zone.AutoScroll = $true
$zone.Padding = New-Object Windows.Forms.Padding(20)

function Etiquette($t, $police, $couleur) {
    $e = New-Object Windows.Forms.Label
    $e.Text = $t
    $e.Font = $police
    $e.ForeColor = Couleur $couleur
    $e.AutoSize = $true
    $e.MaximumSize = New-Object Drawing.Size(560, 0)
    $e.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 4)
    $e
}

function Carte($controles) {
    $p = New-Object Windows.Forms.FlowLayoutPanel
    $p.FlowDirection = 'TopDown'
    $p.WrapContents = $false
    $p.AutoSize = $true
    $p.MinimumSize = New-Object Drawing.Size(600, 0)
    $p.BackColor = Couleur '#FFFFFF'
    $p.Padding = New-Object Windows.Forms.Padding(14)
    $p.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 12)
    $p.Controls.AddRange($controles)
    $zone.Controls.Add($p)
}

$zone.Controls.Add((Etiquette "C'est quoi mon ordi ?" (Police 20 'Bold') '#1D4ED8'))

$barre = New-Object Windows.Forms.Panel
$barre.Size = New-Object Drawing.Size(560, 14)
$barre.BackColor = Couleur '#E2E8F0'
$plein = New-Object Windows.Forms.Panel
$plein.Size = New-Object Drawing.Size([int](5.6 * (100 - $pct)), 14)
$plein.BackColor = Couleur $couleurStatut
$barre.Controls.Add($plein)
Carte @((Etiquette $statut (Police 13 'Bold') $couleurStatut), $barre, (Etiquette 'La barre montre l''espace utilisé.' (Police 9) '#5B6B82'))

foreach ($k in $cartes.Keys) {
    Carte @((Etiquette $k (Police 10 'Bold') '#1D4ED8'), (Etiquette "$($cartes[$k])" (Police 12) '#1F2937'))
}

function Bouton($t, $action) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $t
    $b.Size = New-Object Drawing.Size(294, 44)
    $b.FlatStyle = 'Flat'
    $b.BackColor = Couleur '#2563EB'
    $b.ForeColor = [Drawing.Color]::White
    $b.FlatAppearance.BorderSize = 0
    $b.Font = Police 11 'Bold'
    $b.Add_Click($action)
    $b
}

$boutons = New-Object Windows.Forms.FlowLayoutPanel
$boutons.AutoSize = $true
$boutons.Margin = New-Object Windows.Forms.Padding(0)
$boutons.Controls.Add((Bouton 'Copier' { [Windows.Forms.Clipboard]::SetText($texte) }))
$boutons.Controls.Add((Bouton 'Envoyer à RSL' {
    $r = [Windows.Forms.MessageBox]::Show('Préparer un courriel à service@rslinformatique.ca avec ces informations ?', 'RépareToi', 'YesNo')
    if ($r -eq 'Yes') {
        $sujet = [uri]::EscapeDataString('Les specs de mon ordinateur')
        $corps = [uri]::EscapeDataString($texte)
        Start-Process "mailto:service@rslinformatique.ca?subject=$sujet&body=$corps"
    }
}))
$zone.Controls.Add($boutons)

# --- Enregistrement dans le compte RépareToi ---
$base = 'https://reparetoi-50576-default-rtdb.firebaseio.com'
$champCode = New-Object Windows.Forms.TextBox
$champCode.Size = New-Object Drawing.Size(200, 30)
$champCode.Font = Police 13
$champCode.CharacterCasing = 'Upper'
$champCode.MaxLength = 20
$etat = Etiquette 'Pour enregistrer dans ton compte, colle le code obtenu sur le site.' (Police 10) '#5B6B82'

function Enregistrer {
    # Accepte le code avec ou sans « RT- ».
    $code = $champCode.Text.Trim().ToUpper() -replace '^RT-', ''
    if ($code -notmatch '^[A-Z2-9]{8}$') {
        $etat.Text = 'Le code doit avoir 8 caractères.'
        return
    }
    $etat.Text = 'Envoi en cours...'
    $etat.Refresh()
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $lien = Invoke-RestMethod -Uri "$base/codes/$code.json" -TimeoutSec 20
        if (-not $lien.uid) {
            $etat.Text = 'Code inconnu. Copie un nouveau code sur le site.'
            return
        }
        $noms = @{ 'Ordinateur' = 'ordinateur'; 'Windows' = 'windows'; 'Processeur' = 'processeur'; 'Mémoire' = 'memoire'; 'Carte graphique' = 'graphique'; 'Disques' = 'disques'; 'Lecteur C:' = 'lecteur' }
        $donnees = @{ statut = $statut; date = @{ '.sv' = 'timestamp' } }
        foreach ($k in $noms.Keys) {
            $v = "$($cartes[$k])"
            if ($v.Length -gt 500) { $v = $v.Substring(0, 500) }
            $donnees[$noms[$k]] = $v
        }
        $octets = [Text.Encoding]::UTF8.GetBytes(($donnees | ConvertTo-Json))
        Invoke-RestMethod -Method Put -Uri "$base/dossier/$($lien.uid)/ordis/$code.json" -Body $octets -ContentType 'application/json; charset=utf-8' -TimeoutSec 20 | Out-Null
        $etat.Text = 'Enregistré dans ton compte. Retourne sur le site.'
        $etat.ForeColor = Couleur '#15803D'
        $boutonEnvoi.Enabled = $false
    } catch {
        $etat.Text = 'Échec : code expiré ou déjà utilisé, ou pas d''Internet. Copie un nouveau code.'
        $etat.ForeColor = Couleur '#B91C1C'
    }
}

$boutonEnvoi = Bouton 'Enregistrer dans mon compte' { Enregistrer }
if (-not $Connecte) {
    Carte @((Etiquette 'Mon compte' (Police 13 'Bold') '#1D4ED8'), $champCode, $boutonEnvoi, $etat)
    $zone.Controls.SetChildIndex($zone.Controls[$zone.Controls.Count - 1], 1)
}

# Si le code vient d'être copié sur le site, l'envoi est automatique.
$f.Add_Shown({
    if ($Connecte) { return }
    try {
        $copie = "$([Windows.Forms.Clipboard]::GetText())".Trim()
        if ($copie -cmatch '^RT-[A-Z2-9]{8}$') {
            $champCode.Text = $copie
            Enregistrer
        }
    } catch { }
})

$f.Controls.Add($zone)
[void]$f.ShowDialog()
