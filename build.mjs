import fs from 'node:fs'
import {build} from 'esbuild'
import {bundledLanguages} from 'shiki'
if(!process.env.EDITER_STAGE)throw Error('Run ./build.sh')
const dir=process.env.EDITER_STAGE+'/Editer.app/Contents/Resources/'
fs.mkdirSync(dir+'lang',{recursive:true})
const map=JSON.parse(fs.readFileSync('formats.json'))
const deps={}
for(const id of new Set(Object.values(map))){
 if(id==='plaintext')continue
 const group=(await bundledLanguages[id]()).default
 deps[id]=[...new Set(group.map(g=>g.name))]
 for(const g of group)fs.writeFileSync(dir+'lang/'+g.name+'.js','window.grammars['+JSON.stringify(g.name)+']='+JSON.stringify(g))
}
fs.writeFileSync(dir+'deps.js','window.deps='+JSON.stringify(deps))
for(const f of ['index.html','style.css'])fs.copyFileSync(f,dir+f)
const options={define:{INK_TEST:process.env.QA?'true':'false'},bundle:true,minify:true,loader:{'.ttf':'file'},target:'safari17',legalComments:'eof'}
await build({...options,stdin:{contents:fs.readFileSync('editor.js','utf8')+(process.env.QA?fs.readFileSync('qa.js','utf8'):''),resolveDir:process.cwd()},outfile:dir+'editor.js'})
await build({...options,entryPoints:['node_modules/monaco-editor/esm/vs/editor/editor.worker.js'],outfile:dir+'worker.js'})
fs.writeFileSync(dir+'worker.js','window.workerCode='+JSON.stringify(fs.readFileSync(dir+'worker.js','utf8')))
fs.copyFileSync('LICENSE',dir+'LICENSE.txt')
let notices=fs.readFileSync('THIRD_PARTY.md','utf8')+'\n'+'Editer · Third-party notices\nDark theme rules derived from theme-icube (MIT), TRAE / VS Code. Copyright Microsoft Corporation and contributors.\n'
for(const pkg of ['monaco-editor','shiki','@shikijs/core','@shikijs/langs','@shikijs/engine-oniguruma','@shikijs/monaco','@shikijs/vscode-textmate','marked','dompurify']){
 const path='node_modules/'+pkg+'/'
 for(const file of fs.readdirSync(path).filter(f=>/^(license|thirdpartynotices)/i.test(f)))notices+='\n'+pkg+'\n'+fs.readFileSync(path+file)
}
fs.writeFileSync(dir+'Notices.txt',notices)
