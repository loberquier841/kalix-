# Le bundle Flutter est déjà construit : pas de paquet de débogage.
%global debug_package %{nil}
# Les .so du bundle sont privées : ni exportées ni exigées.
%global __provides_exclude_from ^%{_libdir}/kalix/.*$
%global __requires_exclude ^lib(app|flutter|desktop_drop|file_selector|flutter_secure|url_launcher).*$

Name:           kalix
Version:        1.0.0
Release:        1%{?dist}
Summary:        Gestion financière personnelle locale et chiffrée

License:        GPL-3.0
URL:            https://kalix.app
Source0:        %{name}-%{version}.tar.gz

Requires:       glib2, gtk3, libX11, libxcb, libglvnd-egl, libglvnd-glx, libstdc++, libsecret, xdg-utils, sqlite-libs, jsoncpp
Recommends:     libnotify

%description
KALIX est une application de gestion financière personnelle conçue pour
fonctionner entièrement sur votre appareil. Aucun serveur central, aucune
synchronisation cloud obligatoire : vos données restent sur votre machine,
chiffrées avec AES-256-GCM.

%prep
%setup -q

%install
# Le bundle Flutter (binaire + lib/*.so + data/flutter_assets) doit rester
# groupé : le lanceur résout lib/ et data/ par rapport à son propre dossier.
# On installe donc l'ensemble sous %{_libdir}/%{name} et on expose un
# lanceur dans %{_bindir}.
install -d %{buildroot}%{_libdir}/%{name}
cp -a kalix lib data %{buildroot}%{_libdir}/%{name}/
# L'application ouvre « libsqlite3.so » : on pointe vers la bibliothèque d'exécution.
ln -s %{_libdir}/libsqlite3.so.0 %{buildroot}%{_libdir}/%{name}/lib/libsqlite3.so
install -d %{buildroot}%{_bindir}
cat > %{buildroot}%{_bindir}/kalix <<'LAUNCHER'
#!/bin/sh
exec "%{_libdir}/%{name}/kalix" "$@"
LAUNCHER
chmod 0755 %{buildroot}%{_bindir}/kalix
install -d %{buildroot}%{_datadir}/applications
install -m 0644 kalix.desktop %{buildroot}%{_datadir}/applications/
install -d %{buildroot}%{_datadir}/icons/hicolor/16x16/apps
install -m 0644 icons/hicolor/16x16/apps/fr.kalix.kalix.png %{buildroot}%{_datadir}/icons/hicolor/16x16/apps/
install -d %{buildroot}%{_datadir}/icons/hicolor/24x24/apps
install -m 0644 icons/hicolor/24x24/apps/fr.kalix.kalix.png %{buildroot}%{_datadir}/icons/hicolor/24x24/apps/
install -d %{buildroot}%{_datadir}/icons/hicolor/32x32/apps
install -m 0644 icons/hicolor/32x32/apps/fr.kalix.kalix.png %{buildroot}%{_datadir}/icons/hicolor/32x32/apps/
install -d %{buildroot}%{_datadir}/icons/hicolor/48x48/apps
install -m 0644 icons/hicolor/48x48/apps/fr.kalix.kalix.png %{buildroot}%{_datadir}/icons/hicolor/48x48/apps/
install -d %{buildroot}%{_datadir}/icons/hicolor/64x64/apps
install -m 0644 icons/hicolor/64x64/apps/fr.kalix.kalix.png %{buildroot}%{_datadir}/icons/hicolor/64x64/apps/
install -d %{buildroot}%{_datadir}/icons/hicolor/128x128/apps
install -m 0644 icons/hicolor/128x128/apps/fr.kalix.kalix.png %{buildroot}%{_datadir}/icons/hicolor/128x128/apps/
install -d %{buildroot}%{_datadir}/icons/hicolor/256x256/apps
install -m 0644 icons/hicolor/256x256/apps/fr.kalix.kalix.png %{buildroot}%{_datadir}/icons/hicolor/256x256/apps/
install -d %{buildroot}%{_datadir}/icons/hicolor/512x512/apps
install -m 0644 icons/hicolor/512x512/apps/fr.kalix.kalix.png %{buildroot}%{_datadir}/icons/hicolor/512x512/apps/
install -d %{buildroot}%{_datadir}/glib-2.0/schemas
install -m 0644 fr.kalix.kalix.gschema.xml %{buildroot}%{_datadir}/glib-2.0/schemas/

%post
update-desktop-database %{_datadir}/applications &> /dev/null || :
gtk-update-icon-cache -f -t %{_datadir}/icons/hicolor &> /dev/null || :
glib-compile-schemas %{_datadir}/glib-2.0/schemas &> /dev/null || :

%postun
update-desktop-database %{_datadir}/applications &> /dev/null || :
gtk-update-icon-cache -f -t %{_datadir}/icons/hicolor &> /dev/null || :
glib-compile-schemas %{_datadir}/glib-2.0/schemas &> /dev/null || :

%files
%defattr(-,root,root,-)
%{_bindir}/kalix
%{_libdir}/%{name}
%{_datadir}/applications/kalix.desktop
%{_datadir}/icons/hicolor/16x16/apps/fr.kalix.kalix.png
%{_datadir}/icons/hicolor/24x24/apps/fr.kalix.kalix.png
%{_datadir}/icons/hicolor/32x32/apps/fr.kalix.kalix.png
%{_datadir}/icons/hicolor/48x48/apps/fr.kalix.kalix.png
%{_datadir}/icons/hicolor/64x64/apps/fr.kalix.kalix.png
%{_datadir}/icons/hicolor/128x128/apps/fr.kalix.kalix.png
%{_datadir}/icons/hicolor/256x256/apps/fr.kalix.kalix.png
%{_datadir}/icons/hicolor/512x512/apps/fr.kalix.kalix.png
%{_datadir}/glib-2.0/schemas/fr.kalix.kalix.gschema.xml