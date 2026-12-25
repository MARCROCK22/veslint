<template>
  <div>
    <button type="BUTTON" />
    <button type="Submit" />
    <button type="RESET" />
    <button type="Foo" />
    <button :type="'BUTTON'" />
    <button :type="`Reset`" />
    <button :type="'Foo'" />
    <button :type="a ? 'Submit' : 'FOO'" />
    <button type="buTKon" />
  </div>
</template>
