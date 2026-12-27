const {lua,lauxlib,lualib,to_luastring:s}=require('fengari');const fs=require('fs');
const d=process.argv[2];const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
lua.lua_newtable(L);for(const f of['Parser','Core','Ledger','Shop','Auto','UI']){lua.lua_pushstring(L,s(fs.readFileSync(d+'/'+f+'.lua','utf8')));lua.lua_setfield(L,-2,s(f));}
lua.lua_setglobal(L,s('SRC'));
lua.lua_pushcfunction(L,L=>{console.log(lua.lua_tojsstring(L,1));return 0});lua.lua_setglobal(L,s('LOG'));
if(lauxlib.luaL_dostring(L,s(fs.readFileSync(__dirname+'/'+(process.argv[3]||'board.lua')+'','utf8')))){console.log('ERROR',lua.lua_tojsstring(L,-1));process.exit(1)}
lua.lua_getglobal(L,s('FAILED'));if(lua.lua_tointeger(L,-1)!==0)process.exit(1);
