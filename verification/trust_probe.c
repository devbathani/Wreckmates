#include <Security/Security.h>
#include <stdio.h>
int main(void){
 CFArrayRef anchors=NULL;
 OSStatus rc=SecTrustCopyAnchorCertificates(&anchors);
 printf("SecTrustCopyAnchorCertificates status %d\n", (int)rc);
 if(anchors) CFRelease(anchors);
 return rc==0?0:1;
}
