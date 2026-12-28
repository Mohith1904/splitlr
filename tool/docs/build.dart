/// Makes the pages at /docs on the website from the text in the docs folder.
///
///     dart run tool/docs/build.dart
///
/// The text is Markdown, which GitHub shows as well. What comes out is plain HTML in
/// web/docs, and every build of the website takes that along. test/docs_test.dart fails
/// while the two don't match, and wherever a link leads nowhere.
library;

import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' show WebPDecoder;
import 'package:markdown/markdown.dart';

/// One page of the docs.
class DocPage {
  const DocPage(this.file, this.at, this.name);

  /// In the docs folder.
  final String file;

  /// Its place under /docs. The first one is /docs itself.
  final String at;

  /// In the list beside every page.
  final String name;

  String get out => at.isEmpty ? 'index.html' : '$at/index.html';
}

/// In their order.
const docPages = [
  DocPage('README.md', '', 'Start'),
  DocPage('features.md', 'features', 'Features'),
  DocPage('pages.md', 'pages', 'Pages'),
  DocPage('design.md', 'design', 'Design'),
  DocPage('money.md', 'money', 'Money'),
  DocPage('data.md', 'data', 'Data'),
  DocPage('code.md', 'code', 'Code'),
  DocPage('changes.md', 'changes', 'Changes'),
  DocPage('SETUP.md', 'setup', 'Setup'),
  DocPage('steps.md', 'steps', 'Steps'),
];

/// What a page of the docs has to be right about, and isn't.
class DocProblem implements Exception {
  const DocProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

final _syntax = ExtensionSet(
  const [
    FencedCodeBlockSyntax(),
    HeaderWithIdSyntax(),
    TableSyntax(),
    UnorderedListWithCheckboxSyntax(),
    OrderedListWithCheckboxSyntax(),
  ],
  [InlineHtmlSyntax(), ColorSwatchSyntax(), AutolinkExtensionSyntax()],
);

/// A page while it's being made.
class _Page {
  _Page(this.page, this.nodes);
  final DocPage page;
  final List<Node> nodes;

  /// The headings somebody can link to.
  final ids = <String>{};
  final sections = <(String id, String title)>[];

  String get title => nodes.whereType<Element>().firstWhere((e) => e.tag == 'h1').textContent;
}

/// Every page as HTML, by its place in web/docs. [root] is the folder of the project.
Map<String, String> buildDocs(String root) {
  final all = [for (final p in docPages) _read(root, p)];
  final by = {for (final p in all) p.page.file: p};
  return {for (final p in all) p.page.out: _write(root, p, by)};
}

_Page _read(String root, DocPage page) {
  final text = File('$root/docs/${page.file}').readAsStringSync();
  final out = _Page(page, Document(extensionSet: _syntax).parse(text));
  for (final e in out.nodes.whereType<Element>()) {
    if (!RegExp(r'^h[1-6]$').hasMatch(e.tag)) continue;
    // As GitHub does it: the second one with the same words gets a number.
    final id = e.generatedId!;
    var own = id;
    for (var n = 1; !out.ids.add(own); n++) {
      own = '$id-$n';
    }
    e
      ..generatedId = null
      ..attributes['id'] = own;
    if (e.tag == 'h2') out.sections.add((own, e.textContent));
  }
  return out;
}

String _write(String root, _Page p, Map<String, _Page> all) {
  // From this page to /docs, and to the website.
  final up = p.page.at.isEmpty ? '' : '../';

  String link(String to) {
    if (to.contains(':')) return to;
    final [file, ...rest] = to.split('#');
    final target = file.isEmpty ? p : all[file];
    if (target == null) throw DocProblem('${p.page.file} links to $file, which is no page of the docs');
    if (rest.isNotEmpty && !target.ids.contains(rest.single)) {
      throw DocProblem('${p.page.file} links to $to, and there is no such heading');
    }
    final here = file.isEmpty ? '' : '$up${target.page.at.isEmpty ? '' : '${target.page.at}/'}';
    return rest.isEmpty ? (here.isEmpty ? './' : here) : '$here#${rest.single}';
  }

  Element picture(Element img) {
    const from = '../web/docs/';
    final src = img.attributes['src']!;
    if (!src.startsWith(from)) throw DocProblem('${p.page.file} shows $src, which is not in web/docs');
    final file = File('$root/web/docs/${src.substring(from.length)}');
    if (!file.existsSync()) throw DocProblem('${p.page.file} shows $src, which is not there');
    final size = WebPDecoder().startDecode(file.readAsBytesSync())!;
    final words = img.attributes['title'], wide = size.width > size.height, at = '$up${src.substring(from.length)}';
    return Element(
      'figure',
      [
        // A click shows it as large as it is.
        Element(
          'a',
          [
            Element.empty('img', {
              'src': at,
              'alt': img.attributes['alt'] ?? '',
              'width': '${size.width}',
              'height': '${size.height}',
              'loading': 'lazy',
              'decoding': 'async',
            }),
          ],
          {'href': at},
        ),
        if (words != null) Element('figcaption', [Text(htmlEscape.convert(words))]),
      ],
      {'class': wide ? 'wide' : 'tall'},
    );
  }

  // On a small window every row of a table with three columns or more becomes a block of its
  // own, where each part says what it is.
  Element table(Element e) {
    List<Element> cells(Element row) => [...row.children!.whereType<Element>()];
    final [head, ...rest] = e.children!.whereType<Element>().toList();
    final names = [for (final c in cells(head.children!.first as Element)) c.textContent];
    if (names.length > 2) {
      for (final row in rest.expand((body) => body.children!.whereType<Element>())) {
        final parts = [
          for (final (i, cell) in cells(row).indexed)
            i == 0 ? cell : Element('td', [Element('div', cell.children)], {...cell.attributes, 'data-th': names[i]}),
        ];
        row.children!
          ..clear()
          ..addAll(parts);
      }
    }
    final kind = ['table', if (names.length > 2) 'rows', if (names.first.isEmpty) 'named'];
    return Element('div', [e], {'class': kind.join(' ')});
  }

  void walk(Node node) {
    if (node is! Element) return;
    if (node.tag == 'a') node.attributes['href'] = link(node.attributes['href']!);
    // A long path may only go on in the next line after one of its folders.
    if (node.tag == 'code' && node.children!.length == 1 && node.children!.single is Text) {
      node.children![0] = Text(node.textContent.replaceAll('/', '/<wbr>'));
    }
    if (node.tag != 'pre') node.children?.forEach(walk);
    // Also those inside a list.
    for (final (i, child) in (node.children ?? const <Node>[]).indexed.toList()) {
      if (child is Element && child.tag == 'table') node.children![i] = table(child);
    }
  }

  Node shape(Node node) {
    if (node is Text) {
      // <!-- show: cut --> stands for something only a page can show. GitHub hides it.
      final show = RegExp(r'^\s*<!-- show: ([a-z]+) -->\s*$').firstMatch(node.text)?[1];
      if (show == null) return node;
      final html = File('$root/tool/docs/show/$show.html').readAsStringSync().trim();
      for (final m in RegExp(r'(?:src|poster)="\{docs\}([^"]+)"').allMatches(html)) {
        if (File('$root/web/docs/${m[1]}').existsSync()) continue;
        throw DocProblem('$show.html shows ${m[1]}, which is not there');
      }
      return Text(html.replaceAll('{docs}', up));
    }
    walk(node);
    final e = node as Element, inside = e.children ?? const <Node>[];
    final pictures = inside.whereType<Element>().where((c) => c.tag == 'img').toList();
    if (e.tag == 'p' && pictures.isNotEmpty) {
      return Element('div', [for (final img in pictures) picture(img)], {'class': 'shots'});
    }
    if (e.tag == 'table') return table(e);
    return e;
  }

  // What comes before the first section stands on the page itself, and every section on a
  // tile of its own.
  final parts = <List<Node>>[[]];
  for (final node in p.nodes) {
    if (node is Element && node.tag == 'h2') parts.add([]);
    parts.last.add(shape(node));
  }
  final first = p.nodes.whereType<Element>().firstWhere((e) => e.tag == 'p').textContent;
  final at = docPages.indexOf(p.page);

  final list = [
    for (final other in docPages)
      [
        '<a href="$up${other.at.isEmpty ? (up.isEmpty ? './' : '') : '${other.at}/'}"${other == p.page ? ' aria-current="page"' : ''}>${other.name}</a>',
        if (other == p.page && p.sections.isNotEmpty)
          '<ol>${p.sections.map((s) => '<li><a href="#${s.$1}">${htmlEscape.convert(s.$2)}</a></li>').join()}</ol>',
      ].join('\n'),
  ].map((l) => '<li>$l</li>').join('\n');

  String step(DocPage to, String word) =>
      '<a href="$up${to.at.isEmpty ? '' : '${to.at}/'}"><small>$word</small> ${to.name}</a>';

  return '''
<!DOCTYPE html>
<!-- Made from docs/${p.page.file} by tool/docs/build.dart. Change it there. -->
<html lang="en">
<head>
<meta charset="utf-8">
<title>${at == 0 ? 'Splitlr docs' : 'Splitlr docs: ${p.page.name}'}</title>
<meta name="description" content="${htmlEscape.convert(first)}">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<meta name="theme-color" content="#EDEDED" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#141211" media="(prefers-color-scheme: dark)">
<link rel="icon" type="image/svg+xml" href="$up../icons/mark.svg">
<link rel="preload" href="${up}fonts/wide-500.woff2" as="font" type="font/woff2" crossorigin>
<link rel="preload" href="${up}fonts/text-400.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="${up}style.css">
</head>
<body>
<a class="skip" href="#text">Skip to the text</a>
<header>
<a class="brand" href="${up.isEmpty ? './' : up}"><i role="img" aria-label="Splitlr"></i><b>Docs</b></a>
<a class="open" href="$up../"><span>Open Splitlr</span></a>
</header>
<nav aria-label="Docs">
<details open>
<summary>All pages</summary>
<ul>
$list
</ul>
</details>
</nav>
<main id="text">
<div class="lead">
${renderToHtml(parts.first)}
</div>
${[for (final part in parts.skip(1)) '<section>\n${renderToHtml(part)}\n</section>'].join('\n')}
<footer>
${[if (at > 0) step(docPages[at - 1], 'Before'), if (at + 1 < docPages.length) step(docPages[at + 1], 'Next')].join('\n')}
</footer>
</main>
<script>
// On a small window the list starts closed.
if (matchMedia('(max-width: 959px)').matches) document.querySelector('nav details').open = false;
</script>
</body>
</html>
''';
}

void main() {
  final root = File.fromUri(Platform.script).parent.parent.parent.path;
  var changed = 0;
  for (final MapEntry(key: path, value: html) in buildDocs(root).entries) {
    final file = File('$root/web/docs/$path');
    if (file.existsSync() && file.readAsStringSync() == html) continue;
    file
      ..createSync(recursive: true)
      ..writeAsStringSync(html);
    changed++;
    stdout.writeln('web/docs/$path');
  }
  stdout.writeln(changed == 0 ? 'Nothing has changed' : '$changed pages made');
}
