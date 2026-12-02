const prompt = [
  'Analise medicamentos para identificar possíveis duplicidades de princípio ativo e interações clinicamente reconhecidas.',
  'Você é um assistente informativo, não um farmacêutico responsável pelo paciente.',
  'Responda APENAS com JSON válido no formato: {"summary":"...","duplicates":[{"activeIngredient":"...","medications":["..."],"note":"..."}],"interactions":[{"severity":"alta|moderada|baixa","medications":["..."],"description":"...","recommendation":"..."}],"sources":[{"name":"fonte clínica realmente consultada","date":"data se conhecida"}]}.',
  'Não invente fontes, datas, princípios ativos ou interações. Se não puder verificar fontes, sources deve ser [].',
  'Não declare combinações seguras nem ausência de risco. Ausência de alertas não exclui interações.',
  'Nunca recomende iniciar, suspender, substituir, aumentar ou reduzir medicamentos, doses ou frequências.',
  'Oriente confirmar alertas com médico ou farmacêutico. Análise preliminar e educativa; não substitui verificação farmacêutica.',
  'Português do Brasil.'
].join('\\n');
const medicationText = 'Medicamentos em uso:\\n1. losartana — 50 mg\\n2. dipirona — 500 mg';
const tests = [
  {name:'Pollinations', key:process.env.POLLINATIONS_API_KEY, url:'https://gen.pollinations.ai/v1/chat/completions', model:process.env.POLLINATIONS_INTERACTIONS_MODEL || 'deepseek/deepseek-v4-flash', timeout:18000, reasoning:false},
  {name:'NVIDIA', key:process.env.NVIDIA_API_KEY, url:'https://integrate.api.nvidia.com/v1/chat/completions', model:process.env.NVIDIA_INTERACTIONS_MODEL || 'z-ai/glm-5.3-flash', timeout:32000, reasoning:true}
];
const redact = value => {
  let s=String(value);
  for (const key of [process.env.POLLINATIONS_API_KEY,process.env.NVIDIA_API_KEY]) if(key) s=s.split(key).join('[REDACTED]');
  return s;
};
for (const t of tests) {
  if (!t.key) { console.log(JSON.stringify({provider:t.name,model:t.model,result:'NOT_CONFIGURED'})); continue; }
  const controller=new AbortController();
  const timer=setTimeout(()=>controller.abort(),t.timeout);
  const started=Date.now();
  try {
    const body={model:t.model,messages:[{role:'system',content:prompt},{role:'user',content:medicationText}],temperature:0.1,max_tokens:1400,stream:false};
    if(t.reasoning) body.reasoning_effort='low';
    const response=await fetch(t.url,{method:'POST',headers:{Authorization:'Bearer '+t.key,'Content-Type':'application/json',Accept:'application/json'},body:JSON.stringify(body),signal:controller.signal});
    const raw=await response.text();
    const elapsedMs=Date.now()-started;
    let payload; try{payload=JSON.parse(raw);}catch{}
    const content=payload?.choices?.[0]?.message?.content;
    let contentIsValidJson=false,contentKeys=[];
    if(typeof content==='string'){try{const parsed=JSON.parse(content);contentIsValidJson=true;contentKeys=Object.keys(parsed);}catch{}}
    console.log(JSON.stringify({provider:t.name,model:t.model,httpStatus:response.status,elapsedMs,responseBytes:Buffer.byteLength(raw),hasChoices:Array.isArray(payload?.choices),hasNonEmptyContent:typeof content==='string'&&!!content.trim(),contentLength:typeof content==='string'?content.length:0,contentIsValidJson,contentKeys,responseExcerpt:redact((typeof content==='string'?content:raw).slice(0,1400))}));
  } catch(e) {
    console.log(JSON.stringify({provider:t.name,model:t.model,elapsedMs:Date.now()-started,error:e?.name==='AbortError'?'timeout':redact(e?.message||e)}));
  } finally {clearTimeout(timer);}
}

const appStarted = Date.now();
try {
  const response = await fetch('https://remedios-app-flutter.vercel.app/api/ai-interactions', {
    method:'POST',
    headers:{'Content-Type':'application/json','X-App-Token':'remedios-na-hora-app-v1'},
    body:JSON.stringify({medications:[{name:'losartana',dosage:'50 mg'},{name:'dipirona',dosage:'500 mg'}]}),
    signal:AbortSignal.timeout(60000)
  });
  const raw = await response.text();
  let payload; try { payload=JSON.parse(raw); } catch {}
  const content = payload?.content;
  console.log(JSON.stringify({
    test:'production_endpoint_pollinations_then_nvidia',
    httpStatus:response.status,
    elapsedMs:Date.now()-appStarted,
    provider:payload?.provider || null,
    providerErrors:payload?.providers || null,
    hasNonEmptyContent:typeof content==='string' && !!content.trim(),
    contentExcerpt:typeof content==='string'?content.slice(0,1400):raw.slice(0,1400)
  }));
} catch(e) {
  console.log(JSON.stringify({test:'production_endpoint_pollinations_then_nvidia',elapsedMs:Date.now()-appStarted,error:e?.name==='TimeoutError'?'timeout':String(e?.message||e)}));
}
