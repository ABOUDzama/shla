import re,sys
p=sys.argv[1]
s=open(p).read()
if "theme/flat_theme.dart" not in s:
    s=s.replace("import '../../widgets/base_game_scaffold.dart';","import '../../widgets/base_game_scaffold.dart';\nimport '../../theme/flat_theme.dart';",1)
# fills
s=re.sub(r"Colors\.white\.withValues\(alpha: 0\.\d+\)","Colors.white",s)
# borders / dividers
s=re.sub(r"Colors\.white(10|12|24|30)\b","FlatColors.border",s)
# text greys
s=re.sub(r"Colors\.white(38|54|60|70)\b","FlatColors.ink",s)
# glows and shadows
s=re.sub(r"\n\s*boxShadow: \[\s*(?:const )?BoxShadow\(color: Colors\.black26, blurRadius: \d+\),?\s*\],?","",s)
# scaffold flag
s=re.sub(r"(playerName: widget\.playerName,\n)(\s*)(?!light)",lambda m:m.group(1)+m.group(2)+"light: true,\n"+m.group(2),s,count=1)
# body padding
s=s.replace("EdgeInsets.symmetric(horizontal: 24, vertical: 40)","EdgeInsets.symmetric(horizontal: 24, vertical: 12)")
open(p,'w').write(s)
