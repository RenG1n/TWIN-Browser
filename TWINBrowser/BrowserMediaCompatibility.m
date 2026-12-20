#import "BrowserMediaCompatibility.h"

@implementation BrowserMediaCompatibility

+ (NSString *)inlinePlaybackUserScript {
    return @"(function(){function markVideo(video){video.setAttribute('playsinline','');video.setAttribute('webkit-playsinline','');video.playsInline=true;}function scan(root){if(!root)return;if(root.nodeType===1&&root.tagName==='VIDEO')markVideo(root);if(root.querySelectorAll){var videos=root.querySelectorAll('video');for(var i=0;i<videos.length;i++){markVideo(videos[i]);}}}scan(document);var observer=new MutationObserver(function(records){for(var i=0;i<records.length;i++){var nodes=records[i].addedNodes;for(var j=0;j<nodes.length;j++){scan(nodes[j]);}}});observer.observe(document,{childList:true,subtree:true});})();";
}

+ (NSString *)responsiveViewportUserScript {
    // Preserve a viewport the site adds during parsing or later asynchronous setup.
    // If the site declares its own viewport after our fallback, remove only our fallback.
    return @"(function(){var fallback=null;function siteViewportExists(){var head=document.head;if(!head)return false;var metas=head.querySelectorAll('meta');for(var i=0;i<metas.length;i++){var name=metas[i].getAttribute('name')||'';if(metas[i]!==fallback&&name.toLowerCase()==='viewport')return true;}return false;}function removeFallbackIfNeeded(){if(fallback&&fallback.parentNode&&siteViewportExists()){fallback.parentNode.removeChild(fallback);fallback=null;}}var observer=new MutationObserver(function(){removeFallbackIfNeeded();});if(document.documentElement){observer.observe(document.documentElement,{childList:true,subtree:true,attributes:true,attributeFilter:['name']});}function ensureViewport(){var head=document.head;if(!head||siteViewportExists())return;if(fallback&&fallback.parentNode)return;fallback=document.createElement('meta');fallback.setAttribute('name','viewport');fallback.setAttribute('content','width=device-width, initial-scale=1');fallback.id='twin-responsive-viewport-fallback';head.appendChild(fallback);}if(document.readyState==='loading'){document.addEventListener('DOMContentLoaded',ensureViewport,false);}else{ensureViewport();}})();";
}

+ (NSString *)capabilityReportScript {
    return @"(function(){var video=document.createElement('video');var hls='';try{hls=video.canPlayType('application/vnd.apple.mpegurl')||'';}catch(e){}var mp4='';try{mp4=video.canPlayType('video/mp4')||'';}catch(e){}var videos=Array.prototype.slice.call(document.querySelectorAll('video'),0,3).map(function(v){return {readyState:v.readyState,networkState:v.networkState,paused:v.paused,ended:v.ended,muted:v.muted,hasCurrentSource:!!v.currentSrc,errorCode:v.error?v.error.code:0};});return JSON.stringify({mediaSource:typeof window.MediaSource==='function',managedMediaSource:typeof window.ManagedMediaSource==='function',nativeHLS:hls,mp4:mp4,playsInline:('playsInline' in video),videoCount:document.querySelectorAll('video').length,videoStates:videos,userAgent:navigator.userAgent});})()";
}

@end
