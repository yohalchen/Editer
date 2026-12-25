import * as M from 'monaco-editor/esm/vs/editor/edcore.main.js'
import {createHighlighterCore} from 'shiki/core'
import {createOnigurumaEngine} from 'shiki/engine/oniguruma'
import wasm from 'shiki/wasm'
import {shikiToMonaco} from '@shikijs/monaco'
import {marked} from 'marked'
import DOMPurify from 'dompurify'
import theme from './theme.json'
import formats from './formats.json'
const $=s=>document.querySelector(s)
const post=(op,data={})=>window.webkit.messageHandlers.ink.postMessage({op,...data})
window.onerror=(message,file,line)=>post('error',{message:message+' '+line})
window.onunhandledrejection=e=>post('error',{message:String(e.reason)})
window.MonacoEnvironment={getWorker:()=>new Worker(URL.createObjectURL(new Blob([window.workerCode],{type:'text/javascript'})))}
window.grammars={}
const loads=new Map(), registered=new Set()
const engine=createHighlighterCore({themes:[theme],langs:[],engine:createOnigurumaEngine(wasm)})
const pairs=[['{','}'],['[',']'],['(',')']]
for(const id of ['plaintext',...Object.keys(deps).sort()]){
 $('select').add(new Option(id==='plaintext'?'纯文本':id,id))
 if(id==='plaintext')continue
 M.languages.register({id})
 const marker=['python','shellscript','ruby','yaml','toml','r','powershell'].includes(id)?'#':'//'
 M.languages.setLanguageConfiguration(id,{brackets:pairs,autoClosingPairs:[...pairs,['"','"'],["'","'"]].map(([open,close])=>({open,close})),comments:['html','xml','markdown'].includes(id)?{blockComment:['<!--','-->']}:{lineComment:marker}})
}
function script(id){
 if(!loads.has(id))loads.set(id,new Promise((resolve,reject)=>{
  const el=document.createElement('script')
  el.onload=()=>resolve(grammars[id]);el.onerror=()=>reject(Error(id));el.src='lang/'+id+'.js';document.head.append(el)
 }))
 return loads.get(id)
}
async function highlight(id){
 if(!Object.hasOwn(deps,id)||registered.has(id))return
 const [h,...group]=await Promise.all([engine,...deps[id].map(script)])
 if(registered.has(id))return
 h.loadLanguageSync(...group)
 const facade={editor:{...M.editor},languages:{...M.languages,getLanguages:()=>[{id}]}}
 shikiToMonaco(h,facade)
 registered.add(id)
}
function detect(name,text){
 name=name.toLowerCase()
 if(Object.hasOwn(formats,name))return formats[name]
 for(let i=name.indexOf('.');i>=0;i=name.indexOf('.',i+1))if(formats[name.slice(i)])return formats[name.slice(i)]
 if(name.startsWith('.env.'))return 'dotenv'
 if(name.startsWith('dockerfile.'))return 'docker'
 if(/^#!.*python/.test(text))return 'python'
 if(/^#!.*\b(ba|z|k)?sh\b/.test(text))return 'shellscript'
 if(/^<\?xml/.test(text))return 'xml'
 return 'plaintext'
}
M.editor.defineTheme('ink',{base:'vs-dark',inherit:true,colors:theme.colors,rules:[]})
let size=13,wrap=false,current,timer
const editor=M.editor.create($('#code'),{model:null,theme:'ink',automaticLayout:true,minimap:{enabled:false},fontFamily:'JetBrains Mono, Menlo, monospace',fontSize:size,fontWeight:'500',lineHeight:22,padding:{top:12},lineNumbersMinChars:4,lineDecorationsWidth:11,glyphMargin:false,renderLineHighlight:'line',scrollBeyondLastLine:false,stickyScroll:{enabled:false},unicodeHighlight:{ambiguousCharacters:false,nonBasicASCII:false},bracketPairColorization:{enabled:true},occurrencesHighlight:'off',links:false,quickSuggestions:false,wordBasedSuggestions:'off',folding:true,autoDetectHighContrast:false,hideCursorInOverviewRuler:true,overviewRulerBorder:false})
const docs=new Map(),nav=$('nav'),article=$('article')
function icon(id){
 const i=document.createElement('i')
 if(id==='swift'){
  i.style.color='#f29830'
  i.innerHTML='<svg viewBox="0 0 24 24"><path d="M2 5L13 13 6 3 17 12Q19 8 15 1Q24 9 21 17L23 22Q19 19 16 20Q7 23 1 14Q8 18 12 16Z"/></svg>'
 }else{
  const [symbol,color]=({shellscript:['$','#27dd94'],python:['Py','#25d5e8'],markdown:['M↓','#81cfe0'],javascript:['JS','#ded47e'],typescript:['TS','#80bbff'],json:['{}','#ded47e'],plaintext:['≡','#9599a6']})[id]||['‹/›','#80bbff']
  i.textContent=symbol;i.style.color=color
 }
 return i
}
async function colorFence(code){
 const label=Array.from(code.classList).find(c=>c.startsWith('language-'))?.slice(9).toLowerCase()
 if(!label||code.textContent.length>50000)return
 const id=Object.hasOwn(deps,label)?label:formats['.'+label]
 if(!id||!deps[id])return
 const source=code.textContent
 await highlight(id)
 if(!code.isConnected)return
 const lines=(await engine).codeToTokensBase(source,{lang:id,theme:'ink'})
 const nodes=document.createDocumentFragment()
 lines.forEach((line,n)=>{
  if(n)nodes.append('\n')
  for(const token of line){
   const span=document.createElement('span')
   span.style.color=token.color;span.textContent=token.content;nodes.append(span)
  }
 })
 code.replaceChildren(nodes)
}
function renderPreview(){
 clearTimeout(timer)
 if(!current?.preview)return
 article.innerHTML=DOMPurify.sanitize(marked.parse(current.model.getValue()),{USE_PROFILES:{html:true},FORBID_TAGS:['style','form','input','button','img','video','audio','source'],FORBID_ATTR:['style','id','name','href','src', 'srcset']})
 for(const code of article.querySelectorAll('pre > code'))colorFence(code)
}
function refresh(){
 const d=current
 if(!d)return
 const path=$('#path');path.replaceChildren()
 for(const part of d.path.split('/').filter(Boolean).slice(0,-1)){
  const sep=document.createElement('span');sep.textContent='›';path.append(part,sep)
 }
 path.append(icon(d.lang),d.name);path.title=d.path;path.scrollLeft=path.scrollWidth
 $('select').value=d.lang
 $('#preview').hidden=d.lang!=='markdown'
 $('#preview').textContent=d.preview?'关闭预览':'预览  ⇧⌘V'
 article.hidden=!d.preview
 renderPreview()
}
function dirty(d){return d.model.getAlternativeVersionId()!==d.saved}
function update(d){
 d.tab.classList.toggle('dirty',dirty(d))
 d.close.textContent=dirty(d)?'●':'×'
 post('state',{id:d.id,dirty:dirty(d)})
}
function language(d,id){
 d.lang=id
 if(id!=='markdown')d.preview=false
 M.editor.setModelLanguage(d.model,id)
 highlight(id)
 d.tab.firstChild.replaceWith(icon(id))
 if(current===d)refresh()
}
function activate(d){
 if(!d)return
 if(current!==d){
  if(current){current.state=editor.saveViewState();current.tab.classList.remove('active');current.scroll=article.scrollTop}
  current=d;editor.setModel(d.model);if(d.state)editor.restoreViewState(d.state)
 }
 d.tab.classList.add('active');d.tab.scrollIntoView({block:'nearest',inline:'nearest'})
 refresh();article.scrollTop=d.scroll||0;editor.focus()
 post('active',{id:d.id})
}
function add({id,name,path='',text=''}){
 if(docs.has(id))return activate(docs.get(id))
 const model=M.editor.createModel(text,'plaintext')
 const tab=document.createElement('div'),close=document.createElement('span'),label=document.createElement('span')
 const d={model,id,path,name,tab,label,close,saved:model.getAlternativeVersionId()}
 docs.set(id,d)
 tab.className='tab';tab.title=path||name;label.textContent=name;close.className='close';close.title='关闭 ⌘W'
 tab.append(icon(''),label,close);nav.append(tab)
 tab.onclick=e=>e.target===close?post('close',{id}):activate(d)
 tab.onauxclick=e=>{if(e.button===1)post('close',{id})}
 model.onDidChangeContent(()=>{update(d);if(d===current&&d.preview){clearTimeout(timer);timer=setTimeout(renderPreview,130)}})
 language(d,text.length>1500000?'plaintext':detect(name,text))
 activate(d);update(d)
}
nav.onwheel=e=>{if(Math.abs(e.deltaY)>Math.abs(e.deltaX))nav.scrollLeft+=e.deltaY}
$('#openFile').onclick=$('#home').onclick=()=>post('open')
$('#add').onclick=()=>post('new')
$('select').onchange=e=>{language(current,e.target.value);editor.focus()}
$('#preview').onclick=()=>command('preview')
function command(op,a={}){
 const d=a.id?docs.get(a.id):current
 if(op==='add')return add(a)
 if(!d)return
 switch(op){
 case 'activate':activate(d);break
 case 'remove':{
  const all=[...docs.values()],idx=all.indexOf(d)
  if(current===d){editor.setModel(null);current=null;activate(all[idx+1]||all[idx-1])}
  d.model.dispose();d.tab.remove();docs.delete(d.id)
  if(!current){article.hidden=true;$('#path').replaceChildren();$('#preview').hidden=true}
  break
 }
 case 'saved':
  d.saved=a.version;d.path=a.path;d.tab.title=a.path
  if(a.name!==d.name){d.name=d.label.textContent=a.name;language(d,detect(a.name,d.model.getValue()))}
  update(d);refresh();break
 case 'next':case 'prev':{
  const all=[...docs.values()]
  activate(all[(all.indexOf(d)+(op==='next'?1:all.length-1))%all.length]);break
 }
 case 'preview':if(d.lang==='markdown'){d.preview=!d.preview;refresh()}break
 case 'wrap':editor.updateOptions({wordWrap:(wrap=!wrap)?'on':'off'});break
 case 'larger':case 'smaller':case 'reset':
  size=op==='reset'?13:Math.max(9,Math.min(36,size+(op==='larger'?1:-1)))
  editor.updateOptions({fontSize:size,lineHeight:Math.round(size*1.69)});break
 default:editor.focus();editor.trigger('menu',op,null)
 }
}
window.command=command
window.contents=id=>{const m=docs.get(id).model;return {text:m.getValue(),version:m.getAlternativeVersionId()}}
if(INK_TEST)window.inspectEditor=()=>({language:current.lang,tabs:docs.size,ready:registered.has(current.lang),preview:article.innerText.slice(0,50),dirty:dirty(current),lines:current.model.getLineCount(),offset:editor.getLayoutInfo().contentLeft})
post('ready')
