#!/bin/bash
# Pone la batería propia en una barra ya creada y quita la de KDE. Reinicia plasmashell.
# El orden se escribe con Plasma parado: al cerrarse guarda el suyo.
set -e
r=$(qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
const p = panels()[0], t = p.widgets("org.kde.plasma.systemtray")[0];
if (!p.widgets("org.tahoe.bateria").length) {
  const b = p.addWidget("org.tahoe.bateria"); }
p.currentConfigGroup = ["General"]; const b = p.widgets("org.tahoe.bateria")[0], o = String(p.readConfig("AppletOrder")).split(";").filter(x => x && x != b.id); o.splice(o.indexOf(String(t.id)), 0, b.id); 
t.currentConfigGroup = ["General"];
for (const k of ["extraItems", "shownItems"]) t.writeConfig(k, String(t.readConfig(k)).split(",").filter(x => x !== "org.kde.plasma.battery").join(","));
t.writeConfig("hiddenItems", String(t.readConfig("hiddenItems")).split(",").filter(x => x !== "org.kde.plasma.battery").concat("org.kde.plasma.battery").join(","));
t.reloadConfig(); print(p.id + " " + o.join(";"))')
echo "$r"; set -- $r; [ -n "$2" ]
${PARAR:-systemctl --user stop plasma-plasmashell}
kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group Containments --group "$1" --group General --key AppletOrder "$2"
${ARRANCAR:-systemctl --user start plasma-plasmashell}
