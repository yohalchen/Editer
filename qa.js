window.runChecks=async()=>{
 const h=await engine
 let failures=[]
 for(const id of Object.keys(deps)){
   try{
    await highlight(id)
    h.codeToTokensBase('let x = "中文" // 42',{lang:id,theme:'ink'})
   }catch(e){failures.push([id,String(e)])}
 }
 if(failures.length)throw Error(JSON.stringify(failures))
 const original=current
 command('prev');command('next')
 if(current!==original)throw Error('tab')
 if(current.lang==='markdown'){
   command('preview')
   if(!article.querySelector('h1')||article.querySelector('script,img'))throw Error('preview')
   if(current.name!=='Editer-QA.md')return Object.keys(deps).length
   const edit=()=>editor.trigger('keyboard','type',{text:'新'})
   edit();editor.pushUndoStop()
   if(!dirty(current))throw Error('edit')
   command('undo')
   if(dirty(current))throw Error('undo')
   command('redo')
   if(!dirty(current))throw Error('redo')
   command('undo')
   editor.setPosition({lineNumber:current.model.getLineCount(),column:1})
   editor.trigger('keyboard','type',{text:'已验证 ✅'})
 }
 return Object.keys(deps).length
}
