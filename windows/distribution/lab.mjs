import {readFileSync, writeFileSync} from 'node:fs'
import {resolve} from 'node:path'
const target=process.argv[2]
if(!target) throw Error('Pass a destination for Reverie-Lab.html')
const here=import.meta.url
const read=path=>readFileSync(new URL(path,here),'utf8').replaceAll('\r\n','\n')
const version=read('../ReverieWin/ReverieWin.csproj').match(/<Version>([^<]+)<\/Version>/)[1]
const escape=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;')
const [intro,...chapters]=read('../docs/features-and-tests.md').trim().split('\n## ')
const [title,build,headline,lead,...extra]=intro.trim().split('\n\n')
if(!title.startsWith('# Reverie Lab')||build!=='Reverie for Windows · '+version||extra.length||chapters.length!==6)
    throw Error('Check the gallery title, Windows version and chapters')
const items=new Set()
const sections=chapters.map((chapter,i)=>{
    const [heading,art,table,note,...unknown]=chapter.trim().split('\n\n')
    const match=art.match(/^!\[([^\]]+)\]\((\.\.\/showcase\/(?:guide\/)?[a-z0-9-]+\.png)\)$/)
    if(!match||!table||unknown.length||note && !note.startsWith('> ')) throw Error('Check '+heading)
    const img=readFileSync(new URL(match[2],here)).toString('base64')
    const [labels,rule,...body]=table.split('\n')
    if(labels!=='| 功能 | 画面与体验 | 来源 |'||rule!=='| --- | --- | --- |') throw Error(heading)
    const cards=body.map(line=>{
        const fields=line.split('|').slice(1,-1).map(v=>v.trim())
        const [name,copy,source]=fields
        if(fields.length!==3||!name||!copy||items.has(name)||!['原作移植','Windows 适配','Windows 新增'].includes(source))throw Error(line)
        items.add(name)
        return '<div><dt>'+escape(name)+'<small>'+escape(source)+'</small></dt><dd>'+escape(copy)+'</dd></div>'
    })
    return '<section><h2><span>0'+(i+1)+'</span>'+escape(heading)+'</h2>'+
        '<img alt="'+escape(match[1])+'" src="data:image/png;base64,'+img+'">'+
        '<dl>'+cards.join('')+'</dl>'+(note?'<aside>'+escape(note.slice(2))+'</aside>':'')+'</section>'
})
if(items.size!==25)throw Error('Product inventory changed')
const html=read('./lab.template.html')
    .replaceAll('@@TITLE@@',escape(title.slice(2))).replaceAll('@@VERSION@@',escape(build))
    .replace('@@HEADLINE@@',escape(headline)).replace('@@LEAD@@',escape(lead))
    .replace('@@STORIES@@',()=>sections.join('\n'))
if(/@@[A-Z]+@@|<(?:script|form|input|button|progress)\b/i.test(html))throw Error('Expected a read-only gallery')
writeFileSync(resolve(target),html)
console.log('Reverie Lab '+version+' / '+chapters.length+' scenes / '+items.size+' features')
