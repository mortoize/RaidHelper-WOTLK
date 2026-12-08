-- Generated help index. Body strings are in the optional documentation addon.
local L=_G["Mortoizes_RaidHelper_DocumentationLocale"]
L.guide={order={"installation","chapter-1","chapter-2","chapter-3","chapter-4","chapter-5","chapter-6","chapter-7","chapter-8","chapter-9","chapter-10","chapter-11","chapter-12","chapter-13","localization"},locales={}}
L.guideDataAddon="Mortoizes_RaidHelper_Documentation"
L.guideState="not-ready"
function L:EnsureGuide()
 if self.guideDataReady then self.guideState="ready";return true end
 if self.guideState=="loading"or self.guideState=="error"then return false end
 if InCombatLockdown and InCombatLockdown()then return false end
 self.guideState="loading"
 local ok,reason
 if LoadAddOn then
  local success,value,err=pcall(LoadAddOn,self.guideDataAddon)
  ok=success and value;reason=success and err or value
 end
 if ok and self.guideDataReady then self.guideState="ready";self.guideError=nil;return true end
 self.guideState="error";self.guideError=tostring(reason or"MISSING");return false
end
local function page(code,id,title)
 return setmetatable({title=title},{__index=function(t,key)
  if key~="text"then return end
  if not L:EnsureGuide()then
   return (L.TextID and L:TextID("HELP")or"Help")..": "..L.guideDataAddon.." ("..tostring(L.guideError or"combat")..")"
  end
  local selected=L.guideBodies[code]or{}
  local value=selected[id]or(L.guideBodies.enUS or{})[id]or""
  rawset(t,"text",value);return value
 end})
end
L.guide.locales["enUS"]={
 ["installation"]=page("enUS","installation","Installation and updates"),
 ["chapter-1"]=page("enUS","chapter-1","Quick start"),
 ["chapter-2"]=page("enUS","chapter-2","Calendar and server time"),
 ["chapter-3"]=page("enUS","chapter-3","My characters"),
 ["chapter-4"]=page("enUS","chapter-4","Multiple spec offers"),
 ["chapter-5"]=page("enUS","chapter-5","Saving and synchronization"),
 ["chapter-6"]=page("enUS","chapter-6","Organizer permissions"),
 ["chapter-7"]=page("enUS","chapter-7","Premade in MRC"),
 ["chapter-8"]=page("enUS","chapter-8","Publishing a comp"),
 ["chapter-9"]=page("enUS","chapter-9","Late arrival and withdrawal"),
 ["chapter-10"]=page("enUS","chapter-10","Offline behavior"),
 ["chapter-11"]=page("enUS","chapter-11","Minimap and movers"),
 ["chapter-12"]=page("enUS","chapter-12","Common errors"),
 ["chapter-13"]=page("enUS","chapter-13","Data and retention"),
 ["localization"]=page("enUS","localization","Languages and the EC guide"),
}
L.guide.locales["huHU"]={
 ["installation"]=page("huHU","installation","Telepítés és frissítés"),
 ["chapter-1"]=page("huHU","chapter-1","Gyors kezdés"),
 ["chapter-2"]=page("huHU","chapter-2","Naptár és szerveridő"),
 ["chapter-3"]=page("huHU","chapter-3","Saját karakterek"),
 ["chapter-4"]=page("huHU","chapter-4","Több spec ajánlata"),
 ["chapter-5"]=page("huHU","chapter-5","Mentés és szinkron"),
 ["chapter-6"]=page("huHU","chapter-6","Szervezői jogok"),
 ["chapter-7"]=page("huHU","chapter-7","Premade az MRC-ben"),
 ["chapter-8"]=page("huHU","chapter-8","Comp kihirdetése"),
 ["chapter-9"]=page("huHU","chapter-9","Késés és visszavonás"),
 ["chapter-10"]=page("huHU","chapter-10","Offline működés"),
 ["chapter-11"]=page("huHU","chapter-11","Minimap és mozgatás"),
 ["chapter-12"]=page("huHU","chapter-12","Gyakori hibák"),
 ["chapter-13"]=page("huHU","chapter-13","Adatok és megőrzés"),
 ["localization"]=page("huHU","localization","Nyelvek és az EC súgó"),
}
L.guide.locales["deDE"]={
 ["installation"]=page("deDE","installation","Installation und Aktualisierungen"),
 ["chapter-1"]=page("deDE","chapter-1","Schnellstart"),
 ["chapter-2"]=page("deDE","chapter-2","Kalender und Serverzeit"),
 ["chapter-3"]=page("deDE","chapter-3","Meine Charaktere"),
 ["chapter-4"]=page("deDE","chapter-4","Mehrere Spec Angebote"),
 ["chapter-5"]=page("deDE","chapter-5","Speichern und Synchronisieren"),
 ["chapter-6"]=page("deDE","chapter-6","Organisatorberechtigungen"),
 ["chapter-7"]=page("deDE","chapter-7","Vorgefertigt in MRC"),
 ["chapter-8"]=page("deDE","chapter-8","Veröffentlichen eines Comp"),
 ["chapter-9"]=page("deDE","chapter-9","Verspätete Ankunft und Rücknahme"),
 ["chapter-10"]=page("deDE","chapter-10","Offlineverhalten"),
 ["chapter-11"]=page("deDE","chapter-11","Minimap und Mover"),
 ["chapter-12"]=page("deDE","chapter-12","Häufige Fehler"),
 ["chapter-13"]=page("deDE","chapter-13","Daten und Speicherung"),
 ["localization"]=page("deDE","localization","Sprachen und der EG-Leitfaden"),
}
L.guide.locales["frFR"]={
 ["installation"]=page("frFR","installation","Installation et mises à jour"),
 ["chapter-1"]=page("frFR","chapter-1","Démarrage rapide"),
 ["chapter-2"]=page("frFR","chapter-2","Calendrier et heure du serveur"),
 ["chapter-3"]=page("frFR","chapter-3","Mes personnages"),
 ["chapter-4"]=page("frFR","chapter-4","Plusieurs offres spec"),
 ["chapter-5"]=page("frFR","chapter-5","Enregistrement et synchronisation"),
 ["chapter-6"]=page("frFR","chapter-6","Autorisations de l'organisateur"),
 ["chapter-7"]=page("frFR","chapter-7","Préfabriqué en MRC"),
 ["chapter-8"]=page("frFR","chapter-8","Publication d'un rapport"),
 ["chapter-9"]=page("frFR","chapter-9","Arrivée et retrait tardifs"),
 ["chapter-10"]=page("frFR","chapter-10","Comportement hors ligne"),
 ["chapter-11"]=page("frFR","chapter-11","Minimap et déménageurs"),
 ["chapter-12"]=page("frFR","chapter-12","Erreurs courantes"),
 ["chapter-13"]=page("frFR","chapter-13","Données et conservation"),
 ["localization"]=page("frFR","localization","Les langues et le guide de la CE"),
}
L.guide.locales["esES"]={
 ["installation"]=page("esES","installation","Instalación y actualizaciones"),
 ["chapter-1"]=page("esES","chapter-1","Inicio rápido"),
 ["chapter-2"]=page("esES","chapter-2","Calendario y hora del servidor"),
 ["chapter-3"]=page("esES","chapter-3","Mis personajes"),
 ["chapter-4"]=page("esES","chapter-4","Múltiples ofertas de espectro"),
 ["chapter-5"]=page("esES","chapter-5","Ahorro y sincronización"),
 ["chapter-6"]=page("esES","chapter-6","Autorizaciones de organizador"),
 ["chapter-7"]=page("esES","chapter-7","Fabricado en MRC"),
 ["chapter-8"]=page("esES","chapter-8","Publishing a comp"),
 ["chapter-9"]=page("esES","chapter-9","Llegada tardía y retirada"),
 ["chapter-10"]=page("esES","chapter-10","Comportamiento sin conexión"),
 ["chapter-11"]=page("esES","chapter-11","Minimapa y mudanzas"),
 ["chapter-12"]=page("esES","chapter-12","Errores comunes"),
 ["chapter-13"]=page("esES","chapter-13","Datos y retención"),
 ["localization"]=page("esES","localization","Idiomas y guía de la CE"),
}
L.guide.locales["esMX"]={
 ["installation"]=page("esMX","installation","Instalación y actualizaciones"),
 ["chapter-1"]=page("esMX","chapter-1","Inicio rápido"),
 ["chapter-2"]=page("esMX","chapter-2","Calendario y hora del servidor"),
 ["chapter-3"]=page("esMX","chapter-3","Mis personajes"),
 ["chapter-4"]=page("esMX","chapter-4","Múltiples ofertas de espectro"),
 ["chapter-5"]=page("esMX","chapter-5","Ahorro y sincronización"),
 ["chapter-6"]=page("esMX","chapter-6","Autorizaciones de organizador"),
 ["chapter-7"]=page("esMX","chapter-7","Fabricado en MRC"),
 ["chapter-8"]=page("esMX","chapter-8","Publishing a comp"),
 ["chapter-9"]=page("esMX","chapter-9","Llegada tardía y retirada"),
 ["chapter-10"]=page("esMX","chapter-10","Comportamiento sin conexión"),
 ["chapter-11"]=page("esMX","chapter-11","Minimapa y mudanzas"),
 ["chapter-12"]=page("esMX","chapter-12","Errores comunes"),
 ["chapter-13"]=page("esMX","chapter-13","Datos y retención"),
 ["localization"]=page("esMX","localization","Idiomas y guía de la CE"),
}
L.guide.locales["ruRU"]={
 ["installation"]=page("ruRU","installation","Установка и обновления"),
 ["chapter-1"]=page("ruRU","chapter-1","Быстрый старт"),
 ["chapter-2"]=page("ruRU","chapter-2","Календарь и время сервера"),
 ["chapter-3"]=page("ruRU","chapter-3","Мои персонажи"),
 ["chapter-4"]=page("ruRU","chapter-4","Несколько предложений Spec"),
 ["chapter-5"]=page("ruRU","chapter-5","Экономия и синхронизация"),
 ["chapter-6"]=page("ruRU","chapter-6","Разрешения организаторов"),
 ["chapter-7"]=page("ruRU","chapter-7","Производитель: MRC"),
 ["chapter-8"]=page("ruRU","chapter-8","Публикация Comp"),
 ["chapter-9"]=page("ruRU","chapter-9","Поздний приезд и отвод"),
 ["chapter-10"]=page("ruRU","chapter-10","Оффлайн поведение"),
 ["chapter-11"]=page("ruRU","chapter-11","Минимум-карта и движущие силы"),
 ["chapter-12"]=page("ruRU","chapter-12","Распространенные ошибки"),
 ["chapter-13"]=page("ruRU","chapter-13","Данные и хранение"),
 ["localization"]=page("ruRU","localization","Языки и руководство ЕС"),
}
L.guide.locales["koKR"]={
 ["installation"]=page("koKR","installation","설치 및 업데이트"),
 ["chapter-1"]=page("koKR","chapter-1","빠른 시작"),
 ["chapter-2"]=page("koKR","chapter-2","일정 및 서버 시간"),
 ["chapter-3"]=page("koKR","chapter-3","내 문자"),
 ["chapter-4"]=page("koKR","chapter-4","여러 spec 제안"),
 ["chapter-5"]=page("koKR","chapter-5","저축 및 동기화"),
 ["chapter-6"]=page("koKR","chapter-6","학회소개"),
 ["chapter-7"]=page("koKR","chapter-7","MRC에서 Premade"),
 ["chapter-8"]=page("koKR","chapter-8","의논하기"),
 ["chapter-9"]=page("koKR","chapter-9","늦은 도착 및 출금"),
 ["chapter-10"]=page("koKR","chapter-10","Offline 동작"),
 ["chapter-11"]=page("koKR","chapter-11","Minimap 및 이동"),
 ["chapter-12"]=page("koKR","chapter-12","일반 오류"),
 ["chapter-13"]=page("koKR","chapter-13","자료 및 보유"),
 ["localization"]=page("koKR","localization","언어 및 EC 가이드"),
}
L.guide.locales["zhCN"]={
 ["installation"]=page("zhCN","installation","安装和更新"),
 ["chapter-1"]=page("zhCN","chapter-1","快速启动"),
 ["chapter-2"]=page("zhCN","chapter-2","日历和服务器时间"),
 ["chapter-3"]=page("zhCN","chapter-3","我的人物们"),
 ["chapter-4"]=page("zhCN","chapter-4","多个光谱报价"),
 ["chapter-5"]=page("zhCN","chapter-5","保存和同步"),
 ["chapter-6"]=page("zhCN","chapter-6","组织者权限"),
 ["chapter-7"]=page("zhCN","chapter-7","预制入 MRC"),
 ["chapter-8"]=page("zhCN","chapter-8","出版一份comp"),
 ["chapter-9"]=page("zhCN","chapter-9","迟到和撤离"),
 ["chapter-10"]=page("zhCN","chapter-10","离线行为"),
 ["chapter-11"]=page("zhCN","chapter-11","最小映射和移动器"),
 ["chapter-12"]=page("zhCN","chapter-12","常见错误"),
 ["chapter-13"]=page("zhCN","chapter-13","数据和保留"),
 ["localization"]=page("zhCN","localization","语文和欧共体指南"),
}
L.guide.locales["zhTW"]={
 ["installation"]=page("zhTW","installation","安裝和更新"),
 ["chapter-1"]=page("zhTW","chapter-1","快速啟動"),
 ["chapter-2"]=page("zhTW","chapter-2","日曆和伺服器時間"),
 ["chapter-3"]=page("zhTW","chapter-3","我的人物們"),
 ["chapter-4"]=page("zhTW","chapter-4","多個光譜報價"),
 ["chapter-5"]=page("zhTW","chapter-5","儲存和同步"),
 ["chapter-6"]=page("zhTW","chapter-6","組織者許可權"),
 ["chapter-7"]=page("zhTW","chapter-7","預製入 MRC"),
 ["chapter-8"]=page("zhTW","chapter-8","出版一份comp"),
 ["chapter-9"]=page("zhTW","chapter-9","遲到和撤離"),
 ["chapter-10"]=page("zhTW","chapter-10","離線行為"),
 ["chapter-11"]=page("zhTW","chapter-11","最小對映和移動器"),
 ["chapter-12"]=page("zhTW","chapter-12","常見錯誤"),
 ["chapter-13"]=page("zhTW","chapter-13","資料和保留"),
 ["localization"]=page("zhTW","localization","語文和歐共體指南"),
}
