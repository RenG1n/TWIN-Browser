#import "BrowserMediaCompatibility.h"

@implementation BrowserMediaCompatibility

+ (NSString *)inlinePlaybackUserScript {
    return @"(function(){function markVideo(video){video.setAttribute('playsinline','');video.setAttribute('webkit-playsinline','');video.playsInline=true;}function scan(root){if(!root)return;if(root.nodeType===1&&root.tagName==='VIDEO')markVideo(root);if(root.querySelectorAll){var videos=root.querySelectorAll('video');for(var i=0;i<videos.length;i++){markVideo(videos[i]);}}}scan(document);var observer=new MutationObserver(function(records){for(var i=0;i<records.length;i++){var nodes=records[i].addedNodes;for(var j=0;j<nodes.length;j++){scan(nodes[j]);}}});observer.observe(document,{childList:true,subtree:true});})();";
}

+ (NSString *)responsiveViewportUserScript {
    // Run after the HTML parser has built the head. Running at document-start
    // and inserting a viewport immediately can race the page's own meta tag.
    return @"(function(){function ensureViewport(){var head=document.head;if(!head)return;if(head.querySelector('meta[name=viewport]'))return;var viewport=document.createElement('meta');viewport.name='viewport';viewport.content='width=device-width, initial-scale=1';head.appendChild(viewport);}if(document.readyState==='loading'){document.addEventListener('DOMContentLoaded',ensureViewport,false);}else{ensureViewport();}})();";
}

+ (NSString *)capabilityReportScript {
    return @"(function(){var video=document.createElement('video');var hls='';try{hls=video.canPlayType('application/vnd.apple.mpegurl')||'';}catch(e){}var mp4='';try{mp4=video.canPlayType('video/mp4')||'';}catch(e){}var videos=Array.prototype.slice.call(document.querySelectorAll('video'),0,3).map(function(v){return {readyState:v.readyState,networkState:v.networkState,paused:v.paused,ended:v.ended,muted:v.muted,hasCurrentSource:!!v.currentSrc,errorCode:v.error?v.error.code:0};});return JSON.stringify({mediaSource:typeof window.MediaSource==='function',managedMediaSource:typeof window.ManagedMediaSource==='function',nativeHLS:hls,mp4:mp4,playsInline:('playsInline' in video),videoCount:document.querySelectorAll('video').length,videoStates:videos,userAgent:navigator.userAgent});})()";
}

@end
