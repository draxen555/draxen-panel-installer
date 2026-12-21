;(()=>{const fix=()=>{document.title=document.title.replace(/Pterodactyl|ABGame/g,"draxen");
const w=document.createTreeWalker(document.body,NodeFilter.SHOW_TEXT);let n;
while(n=w.nextNode()){if(n.parentElement==null||["SCRIPT","STYLE","TEXTAREA"].includes(n.parentElement.tagName))continue;
let t=n.nodeValue.replace(/Pterodactyl Software/g,"draxen").replace(/Pterodactyl/g,"draxen").replace(/ABGame/g,"draxen");if(t==n.nodeValue)continue;n.nodeValue=t}
document.querySelectorAll("svg").forEach(s=>{const a=(s.getAttribute("aria-label")||"")+((s.querySelector("title")||{}).textContent||"");
const auth=location.pathname.includes("/auth/");
if((/draxen/i.test(a)||auth)&&s.dataset.draxen==null){s.dataset.draxen="1";const i=document.createElement("img");i.src="/branding/logo.png";i.alt="draxen";i.style.cssText="display:block;margin:0 auto 16px;width:96px;height:96px;object-fit:contain";s.replaceWith(i)}});
document.querySelectorAll("img").forEach(i=>{if(/draxen/i.test(i.alt||"")){i.alt="draxen";i.src="/branding/logo.png"}})};
setTimeout(fix,600);setTimeout(fix,1800);setTimeout(fix,3500)})();
