"""Generate an original EPUB3 smoke-test booklet without user data."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import xml.etree.ElementTree as ET
out=Path(__file__).resolve().parent.parent/'release/koreados-9.1.4-preview1'
out.mkdir(parents=True,exist_ok=True)
def doc(title,body):
    return f"""<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="zh-CN">
    <head><title>{title}</title><style>body {{line-height:1.6}} a {{text-decoration:underline}} sup {{font-size:.75em}}</style></head>
    <body><h1>{title}</h1>{body}</body></html>"""
files={
'META-INF/container.xml':"""<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="book.opf" media-type="application/oebps-package+xml"/></rootfiles></container>""",
'book.opf':"""<package xmlns="http://www.idpf.org/2007/opf" unique-identifier="uid" version="3.0" xml:lang="zh-CN">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>koreados · 注释体验册</dc:title><dc:identifier id="uid">urn:uuid:f1e35db4-f125-4aa1-ae48-550e538c4a81</dc:identifier><dc:language>zh-CN</dc:language><dc:creator>koreados</dc:creator><meta property="dcterms:modified">2026-12-29T00:00:00Z</meta></metadata>
<manifest><item id="intro" href="intro.xhtml" media-type="application/xhtml+xml"/><item id="notes" href="notes.xhtml" media-type="application/xhtml+xml"/><item id="next" href="next.xhtml" media-type="application/xhtml+xml"/><item id="nav" href="nav.xhtml" properties="nav" media-type="application/xhtml+xml"/></manifest>
<spine><itemref idref="intro"/><itemref idref="next"/><itemref idref="notes"/></spine></package>""",
'nav.xhtml':doc("目录",'<nav epub:type="toc"><ol><li><a href="intro.xhtml">雨夜书店</a></li><li><a href="next.xhtml#next">第二章 清晨</a></li></ol></nav>'),
'intro.xhtml':doc("雨夜书店","""<p>晚上九点，许宁推开书店的门。雨水顺着伞尖落在一块青砖上，身后的铜铃响了两声。柜台上摊着一本旧书，扉页上有一枚藏书票<sup><a epub:type="noteref" role="doc-noteref" id="ref1" href="notes.xhtml#n1">①</a></sup>。</p>
<p>「这本书以前有很多主人吗？」</p><p>店主笑了笑，从书里抽出一张写满字的便笺<sup><a epub:type="noteref" id="ref2" href="notes.xhtml#n2">[2]</a></sup>。</p>
<p>试试点上面的 ① 和 [2]。第一条很短，第二条可以分页。点击弹窗外的正文，看看是否仍在这一页。</p>
<p>再试试<a href="next.xhtml#next">第二章 清晨</a>，然后点左下角返回原文。</p>
<p><a href="https://example.org/">外部链接演示</a>（可直接关闭确认框）</p>"""),
'next.xhtml':doc("第二章 清晨","""<p>第二天清早，许宁把读完的书放回柜台。那张便笺在书里多停了一夜，背面又多了一行字。</p><p>点左下角「返回原文」，回到雨夜书店。</p>""").replace("<h1>",'<h1 id="next">'),
'notes.xhtml':doc("注释","""<aside epub:type="footnote" role="doc-footnote" id="n1"><p>① 藏书票是贴在书中的小幅图画或印记，常用来标明藏书者。</p></aside>
<aside epub:type="footnote" id="n2"><p>[2] 便笺的正面记着几位读者留下的片段。第一行用铅笔写成，笔迹淡得像是隔了一层雾。</p><p>我在一列慢车上读完了这本书。车子经过一座长桥，玻璃窗上全是水，看不见江岸。对面的小男孩问，书里的那个人后来找到回家的路了吗？我说，也许再过几页就知道了。</p><p>第二行是蓝墨水。读到这里时，阳台上那盆薄荷长出了新叶。我剪了一小枝夹进书里，后来又担心弄脏纸，便把它取了出来。你如果闻到一点薄荷味，那就是它留下来的。</p><p>再往下，字迹忽然变得很大。今天外面又下雨了，我把这本书还给书店，等天晴再来看看它去了哪里。</p><p>最后一行写在背面。雨已经停了。谢谢你们陪我坐到天亮。</p></aside>""")}
for name,data in files.items():
    for node in ET.fromstring(data).iter():
        ref=node.get('href','')
        if not ref or ref.startswith("https://"):continue
        path,sep,anchor=ref.partition('#')
        assert path in files
        if sep:assert any(x.get('id')==anchor for x in ET.fromstring(files[path]).iter())
with ZipFile(out/'koreados-注释体验册.epub','w') as z:
    z.writestr('mimetype','application/epub+zip')
    for n,v in files.items():z.writestr(n,v,compress_type=ZIP_DEFLATED)
    assert z.testzip() is None
