#import "BrowserMediaCompatibility.h"

@implementation BrowserMediaCompatibility

+ (NSString *)inlinePlaybackUserScript {
    return @"(function(){function markVideo(video){video.setAttribute('playsinline','');video.setAttribute('webkit-playsinline','');video.playsInline=true;}function scan(root){if(!root)return;if(root.nodeType===1&&root.tagName==='VIDEO')markVideo(root);if(root.querySelectorAll){var videos=root.querySelectorAll('video');for(var i=0;i<videos.length;i++){markVideo(videos[i]);}}}scan(document);var observer=new MutationObserver(function(records){for(var i=0;i<records.length;i++){var nodes=records[i].addedNodes;for(var j=0;j<nodes.length;j++){scan(nodes[j]);}}});observer.observe(document,{childList:true,subtree:true});})();";
}

@end
